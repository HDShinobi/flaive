package xyz.losslessmusic.app.importer

import java.io.EOFException
import java.io.FilterInputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.charset.CharacterCodingException
import java.nio.charset.Charset
import java.nio.charset.CodingErrorAction
import java.util.zip.Inflater
import java.util.zip.InflaterInputStream

internal data class ZipEntryInfo(
    val name: String, val headerOffset: Long, val compressedSize: Long, val size: Long,
    val method: Int, val crc: Long?, val encrypted: Boolean,
    /** [headerOffset] is already where the content starts. */
    val atData: Boolean = false,
    /** How an encrypted entry can be opened, or null when we cannot. */
    val lock: ArchiveLock? = null,
) {
    val readable: Boolean get() = (!encrypted || lock != null) && (method == STORED || method == DEFLATED)

    companion object {
        const val STORED = 0
        const val DEFLATED = 8
    }
}

/** Lists a .zip on a file host from its index at the end, without downloading the archive. */
internal object RemoteZip {
    private const val END_SIZE = 22
    private const val MAX_COMMENT = 0xFFFF
    private const val MAX_DIRECTORY = 32L * 1024 * 1024
    const val MAX_ENTRIES = 50_000
    private const val END_SIGNATURE = 0x06054b50
    private const val END64_SIGNATURE = 0x06064b50
    private const val LOCATOR64_SIGNATURE = 0x07064b50
    private const val ENTRY_SIGNATURE = 0x02014b50
    private const val HEADER_SIGNATURE = 0x04034b50
    private const val AES = 99
    private const val UINT32_MAX = 0xFFFFFFFFL

    fun list(file: RemoteFile, cancel: ImportCancel? = null, maxEntries: Int = MAX_ENTRIES): List<ZipEntryInfo> {
        // Asking for the end reveals the size too, which saves a request.
        val ending = if (file.size < 0) file.openEnd(END_SIZE + MAX_COMMENT, cancel) else null
        val size = try {
            file.requireSize(cancel)
        } catch (e: ImportException) {
            ending?.close()
            throw e
        }
        val tailStart = maxOf(0, size - END_SIZE - MAX_COMMENT)
        val tail = if (ending == null) read(file, tailStart, (size - tailStart).toInt(), cancel)
            else ByteBuffer.wrap(ending.use { it.readExactly((size - tailStart).toInt()) }).order(ByteOrder.LITTLE_ENDIAN)
        val end = (tail.limit() - END_SIZE downTo 0).firstOrNull {
            tail.getInt(it) == END_SIGNATURE && it + END_SIZE + uint16(tail, it + 20) == tail.limit()
        } ?: throw corrupt("This is not a complete .zip file")

        var count = uint16(tail, end + 10).toLong()
        var directorySize = uint32(tail, end + 12)
        var directoryOffset = uint32(tail, end + 16)
        var directoryEnd = tailStart + end
        if (count == 0xFFFFL || directorySize == UINT32_MAX || directoryOffset == UINT32_MAX) {
            val locator = end - 20
            if (locator >= 0 && tail.getInt(locator) == LOCATOR64_SIGNATURE) {
                val recordOffset = tail.getLong(locator + 8)
                if (recordOffset < 0 || recordOffset + 56 > size) throw corrupt("Damaged .zip index")
                val record = read(file, recordOffset, 56, cancel)
                if (record.getInt(0) != END64_SIGNATURE) throw corrupt("Damaged .zip index")
                count = record.getLong(32)
                directorySize = record.getLong(40)
                directoryOffset = record.getLong(48)
                directoryEnd = recordOffset
            }
        }
        // Data glued in front of the archive shifts every offset by the same amount.
        val shift = directoryEnd - directorySize - directoryOffset
        if (directorySize !in 0..MAX_DIRECTORY || directoryOffset < 0 || shift < 0) throw corrupt("Damaged .zip index")
        if (directorySize == 0L) return emptyList()

        val start = directoryOffset + shift
        val directory = if (start >= tailStart) {
            tail.duplicate().order(ByteOrder.LITTLE_ENDIAN).apply {
                position((start - tailStart).toInt())
                limit(position() + directorySize.toInt())
            }.slice().order(ByteOrder.LITTLE_ENDIAN)
        } else {
            read(file, start, directorySize.toInt(), cancel)
        }
        return try {
            parse(directory, count, shift, size, maxEntries)
        } catch (e: IndexOutOfBoundsException) {
            throw corrupt("Damaged .zip index")
        }
    }

    private fun parse(
        directory: ByteBuffer, count: Long, shift: Long, archiveSize: Long, maxEntries: Int,
    ): List<ZipEntryInfo> {
        val entries = ArrayList<ZipEntryInfo>()
        var at = 0
        while (at + 46 <= directory.limit() && entries.size < count) {
            if (directory.getInt(at) != ENTRY_SIGNATURE) throw corrupt("Damaged .zip index")
            if (entries.size >= maxEntries) {
                throw ImportException(ImportException.UNSUPPORTED, "This .zip holds too many files")
            }
            val flags = uint16(directory, at + 8)
            var compressed = uint32(directory, at + 20)
            var size = uint32(directory, at + 24)
            val nameLength = uint16(directory, at + 28)
            val extraLength = uint16(directory, at + 30)
            var offset = uint32(directory, at + 42)
            val rawName = bytes(directory, at + 46, nameLength)
            var name = decodeName(rawName, utf8 = flags and 0x800 != 0)

            var method = uint16(directory, at + 10)
            var crc: Long? = uint32(directory, at + 16)
            var lock: ArchiveLock? = null
            if (flags and 1 != 0 && flags and 0x40 == 0 && method != AES) {
                // Written before the checksum is known, an entry is checked against its time instead.
                lock = ZipLegacyLock(directory.get(at + if (flags and 8 != 0) 13 else 19).toInt() and 0xFF)
            }

            var extra = at + 46 + nameLength
            val extraEnd = extra + extraLength
            while (extra + 4 <= extraEnd) {
                val id = uint16(directory, extra)
                val length = uint16(directory, extra + 2)
                val data = extra + 4
                if (data + length > extraEnd) break
                when (id) {
                    0x0001 -> { // 64-bit values, present only for the fields that overflowed
                        var field = data
                        fun next() = directory.getLong(field).also { field += 8 }
                        if (size == UINT32_MAX) size = next()
                        if (compressed == UINT32_MAX) compressed = next()
                        if (offset == UINT32_MAX) offset = next()
                    }
                    0x9901 -> if (length >= 7 && method == AES && directory.get(data + 4) in 1..3) {
                        lock = ZipAesLock(directory.get(data + 4).toInt())
                        method = uint16(directory, data + 5)
                        if (uint16(directory, data) == 2) crc = null // has its own check
                    }
                    0x7075 -> if (length > 5) name = String(bytes(directory, data + 5, length - 5), Charsets.UTF_8)
                }
                extra = data + length
            }
            if (size < 0 || compressed < 0 || offset < 0 || offset + shift + compressed > archiveSize) {
                throw corrupt("Damaged .zip index")
            }
            entries += ZipEntryInfo(name, offset + shift, compressed, size, method,
                crc, encrypted = flags and 1 != 0, lock = lock)
            at = extraEnd + uint16(directory, at + 32)
        }
        return entries
    }

    /** Where the entry's data starts; its local header may be longer than the index says. */
    fun dataOffset(file: RemoteFile, headerOffset: Long, cancel: ImportCancel? = null): Long {
        val header = read(file, headerOffset, 30, cancel)
        if (header.getInt(0) != HEADER_SIGNATURE) throw corrupt("Damaged .zip entry")
        return headerOffset + 30 + uint16(header, 26) + uint16(header, 28)
    }

    private fun decodeName(bytes: ByteArray, utf8: Boolean): String {
        if (utf8) return String(bytes, Charsets.UTF_8)
        // Many tools write UTF-8 without setting the flag.
        return try {
            Charsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                .onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(bytes)).toString()
        } catch (_: CharacterCodingException) {
            String(bytes, runCatching { Charset.forName("IBM437") }.getOrDefault(Charsets.ISO_8859_1))
        }
    }

    private fun read(file: RemoteFile, offset: Long, length: Int, cancel: ImportCancel?): ByteBuffer {
        if (length <= 0) throw corrupt("This is not a complete .zip file")
        val bytes = file.open(offset, length.toLong(), cancel).use { it.readExactly(length) }
        return ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
    }

    private fun bytes(buffer: ByteBuffer, at: Int, length: Int): ByteArray =
        ByteArray(length).also { for (i in it.indices) it[i] = buffer.get(at + i) }
    private fun uint16(buffer: ByteBuffer, at: Int) = buffer.getShort(at).toInt() and 0xFFFF
    private fun uint32(buffer: ByteBuffer, at: Int) = buffer.getInt(at).toLong() and UINT32_MAX
    private fun corrupt(message: String) = ImportException(ImportException.CORRUPT, message)
}

/** Raw deflate data as stored in a .zip. Closing also closes [source]. */
internal class RawInflateStream(source: InputStream) : InflaterInputStream(source, Inflater(true), 64 * 1024) {
    private var padded = false

    override fun fill() {
        len = `in`.read(buf, 0, buf.size)
        if (len < 0) {
            // Raw deflate needs one byte past the end to finish.
            if (padded) throw EOFException("Compressed data ended early")
            padded = true
            buf[0] = 0
            len = 1
        }
        inf.setInput(buf, 0, len)
    }

    override fun close() {
        super.close()
        inf.end() // not released by the superclass when the inflater is passed in
    }
}

/** Ends after [remaining] bytes even when the source has more. */
internal class LimitedStream(source: InputStream, private var remaining: Long) : FilterInputStream(source) {
    override fun read(): Int {
        val one = ByteArray(1)
        return if (read(one, 0, 1) < 0) -1 else one[0].toInt() and 0xFF
    }

    override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
        if (length == 0) return 0
        if (remaining <= 0) return -1
        val count = super.read(buffer, offset, minOf(length.toLong(), remaining).toInt())
        if (count > 0) remaining -= count
        return count
    }

    override fun skip(count: Long): Long = super.skip(minOf(count, remaining)).also { remaining -= it }
    override fun available(): Int = minOf(super.available().toLong(), remaining).toInt()
    override fun markSupported() = false
}
