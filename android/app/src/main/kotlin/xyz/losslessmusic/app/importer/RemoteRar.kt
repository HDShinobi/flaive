package xyz.losslessmusic.app.importer

import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.CRC32

/**
 * Lists a .rar on a file host by hopping from header to header, without downloading the archive.
 * Only files stored without compression can be read, which is how WinRAR keeps FLAC and MP3.
 */
internal object RemoteRar {
    private const val UNSUPPORTED_METHOD = -1
    private const val WINDOW = 64 * 1024
    private const val MAX_HEADER = 2 * 1024 * 1024
    private const val MAX_NAME = 0xFFFF
    /** All headers of one archive together. */
    private const val MAX_HEADERS = 32L * 1024 * 1024
    private const val MAX_QUICK_OPEN = 16L * 1024 * 1024
    /** Files larger than the window cost one request each. */
    private const val MAX_REQUESTS = 400
    private val SIGNATURE4 = byteArrayOf(0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x00)
    private val SIGNATURE5 = byteArrayOf(0x52, 0x61, 0x72, 0x21, 0x1A, 0x07, 0x01, 0x00)

    fun list(
        file: RemoteFile, cancel: ImportCancel? = null, maxEntries: Int = RemoteZip.MAX_ENTRIES, password: String? = null,
    ): List<ZipEntryInfo> {
        val source = Source(file, file.requireSize(cancel), cancel)
        return try {
            when {
                source.startsWith(SIGNATURE5) -> list5(source, maxEntries, password)
                source.startsWith(SIGNATURE4) -> list4(source, maxEntries)
                else -> throw corrupt()
            }
        } catch (e: IndexOutOfBoundsException) {
            throw corrupt()
        }
    }

    // ------------------------------------------------------------ RAR 5

    private fun list5(source: Source, maxEntries: Int, password: String?): List<ZipEntryInfo> {
        val entries = ArrayList<ZipEntryInfo>()
        var copies = emptyMap<Long, ByteArray>()
        var checkedPassword = false
        var secrets: Rar5Lock.Secrets? = null // set once even the file names turn out to be encrypted
        var headers = 0L
        var at = SIGNATURE5.size.toLong()
        while (at < source.size) {
            val locked = secrets?.let { lockedHeader5(source, at, it, checkedPassword) }
            val header = locked?.first ?: copies[at] ?: header5(source, at)
            headers += header.size
            if (headers > MAX_HEADERS) throw tooMany()
            val total = header.size
            val fields = Fields(header, 4)
            val length = fields.number()
            val type = fields.number().toInt()
            val flags = fields.number().toInt()
            val extra = if (flags and 0x01 != 0) fields.number() else 0
            val packed = if (flags and 0x02 != 0) fields.number() else 0
            val data = at + (locked?.second ?: total)
            if (extra !in 0..length || packed < 0 || packed > source.size - data) throw corrupt()
            when (type) {
                1 -> if (secrets == null) copies = quickOpen(source, at, header, total - extra.toInt())
                2 -> {
                    room(entries, maxEntries)
                    entries += file5(fields, flags, data, packed, header, total - extra.toInt())
                }
                4 -> {
                    // Each one costs a slow key: a file must not ask for that over and over.
                    if (secrets != null) throw corrupt()
                    if (password == null) throw ImportException(ImportException.LOCKED, "This .rar needs a password")
                    fields.number() // version
                    val checked = fields.number() and 1L != 0L
                    val key = key5(fields, checked) { }
                    secrets = key.secrets(password)
                    checkedPassword = checked
                }
                5 -> return entries
            }
            at = data + packed
        }
        return entries
    }

    private fun header5(source: Source, at: Long): ByteArray {
        val prefix = Fields(source.read(at, minOf(16, source.size - at).toInt()), 4)
        val length = prefix.number()
        if (length !in 1..MAX_HEADER) throw corrupt()
        return source.read(at, prefix.at + length.toInt()).also { if (!intact(it)) throw corrupt() }
    }

    /** An encrypted header and how much room it takes in the archive, its own starting value included. */
    private fun lockedHeader5(source: Source, at: Long, secrets: Rar5Lock.Secrets, checked: Boolean): Pair<ByteArray, Int> {
        val iv = source.read(at, 16)
        fun plain(size: Int) = Rar5Lock.cipher(secrets.aes, iv).doFinal(source.read(at + 16, size))
        // Without a stored check, a wrong password shows only here.
        fun unreadable() = if (checked) corrupt() else ArchiveLock.wrongPassword()
        val prefix = Fields(plain(16), 4)
        val length = prefix.number()
        if (length !in 1..MAX_HEADER || length + 16 > source.size - at) throw unreadable()
        val size = prefix.at + length.toInt()
        val padded = (size + 15) / 16 * 16
        val header = plain(padded).copyOf(size)
        if (!intact(header)) throw unreadable()
        return header to 16 + padded
    }

    /** [between] reads what a file record keeps between salt and check. */
    private fun key5(fields: Fields, checked: Boolean, between: () -> Unit): Rar5Lock.Key {
        val count = fields.bytes(1)[0].toInt() and 0xFF
        val salt = fields.bytes(16)
        between()
        return Rar5Lock.Key(salt, count, if (checked) fields.bytes(12) else null)
    }

    private fun intact(header: ByteArray) =
        CRC32().apply { update(header, 4, header.size - 4) }.value == uint32(header, 0)

    /**
     * Copies of the headers, by position, that WinRAR gathers near the end of the archive.
     * It may leave some out, and without any the walk still works, only slower.
     */
    private fun quickOpen(source: Source, main: Long, header: ByteArray, extraStart: Int): Map<Long, ByteArray> {
        val copies = HashMap<Long, ByteArray>()
        try {
            val extra = Fields(header, extraStart)
            var block = 0L
            while (extra.at < header.size) {
                val next = extra.end()
                if (extra.number() == 1L && extra.number() and 1L != 0L) block = main + extra.number()
                extra.at = next
            }
            if (block <= main || block >= source.size) return emptyMap()

            val service = header5(source, block)
            val about = Fields(service, 4)
            about.number()
            val type = about.number()
            val flags = about.number()
            if (type != 3L || flags and 0x02 == 0L) return emptyMap()
            if (flags and 0x01 != 0L) about.number()
            val size = about.number()
            if (size !in 1..MAX_QUICK_OPEN) return emptyMap()
            val data = Fields(source.read(block + service.size, size.toInt()), 0)
            while (data.at < size) {
                data.skip(4) // checksum; every copied header carries its own
                val end = data.end()
                data.number() // flags
                val offset = block - data.number()
                val length = data.number()
                // Inside its own record, so all copies together never exceed the block.
                if (length > end - data.at) throw corrupt()
                val copy = data.bytes(length)
                if (copy.size > 5 && intact(copy)) copies[offset] = copy
                data.at = end
            }
        } catch (e: ImportException) {
            if (e.transient || e.code == ImportException.CANCELLED) throw e
        } catch (_: IndexOutOfBoundsException) {
            // Use what was read so far.
        }
        return copies
    }

    private fun file5(fields: Fields, flags: Int, data: Long, packed: Long, header: ByteArray, extraStart: Int): ZipEntryInfo {
        val fileFlags = fields.number().toInt()
        val size = fields.number()
        fields.number() // attributes
        if (fileFlags and 0x02 != 0) fields.skip(4) // modification time
        val crc = if (fileFlags and 0x04 != 0) uint32(header, fields.skip(4)) else null
        val method = (fields.number() shr 7).toInt() and 7
        fields.number() // operating system
        val name = String(fields.bytes(fields.number().also { if (it > MAX_NAME) throw corrupt() }), Charsets.UTF_8)

        var encrypted = false
        var lock: ArchiveLock? = null
        val extra = Fields(header, extraStart)
        while (extra.at < header.size) {
            val next = extra.end()
            if (extra.number() == 1L) {
                encrypted = true
                // A record too short for its key leaves the song unreadable, not the whole list.
                if (extra.number() == 0L && next - extra.at >= 34) {
                    val how = extra.number()
                    val checked = how and 1L != 0L
                    if (next - extra.at >= if (checked) 45 else 33) {
                        var iv = ByteArray(0)
                        val key = key5(extra, checked) { iv = extra.bytes(16) }
                        lock = Rar5Lock(key, iv, keyedCrc = how and 2L != 0L)
                    }
                }
            }
            extra.at = next
        }
        val split = flags and 0x18 != 0
        val stored = method == 0 && !split && fileFlags and 0x08 == 0 &&
            packed == if (encrypted) (size + 15) / 16 * 16 else size
        return entry(name, data, packed, size, stored, crc, encrypted, folder = fileFlags and 0x01 != 0, lock)
    }

    // ------------------------------------------------------------ RAR 1.5 to 4

    private fun list4(source: Source, maxEntries: Int): List<ZipEntryInfo> {
        val entries = ArrayList<ZipEntryInfo>()
        var headers = 0L
        var at = SIGNATURE4.size.toLong()
        while (at + 7 <= source.size) {
            val start = source.read(at, 7)
            val type = u8(start, 2)
            val flags = uint16(start, 3)
            val length = uint16(start, 5)
            if (type !in 0x72..0x7B || length < 7) throw corrupt()
            val header = source.read(at, length)
            headers += length
            if (headers > MAX_HEADERS) throw tooMany()
            var packed = if (type == 0x74 || flags and 0x8000 != 0) uint32(header, 7) else 0
            if (type == 0x73 && flags and 0x80 != 0) {
                throw ImportException(ImportException.UNSUPPORTED, "This .rar needs a password")
            }
            if (type == 0x7B) return entries
            if (type == 0x74) {
                var size = uint32(header, 11)
                val wide = flags and 0x100 != 0
                if (wide) {
                    packed += uint32(header, 32) shl 32
                    size += uint32(header, 36) shl 32
                }
                val nameAt = if (wide) 40 else 32
                val raw = header.copyOfRange(nameAt, nameAt + uint16(header, 26))
                val split = flags and 0x03 != 0
                val stored = u8(header, 25) == 0x30 && !split && size == packed
                room(entries, maxEntries)
                entries += entry(if (flags and 0x200 != 0) name4(raw) else String(raw, Charsets.UTF_8), at + length,
                    packed, size, stored, uint32(header, 16), flags and 0x04 != 0, folder = flags and 0xE0 == 0xE0)
            }
            if (packed < 0 || packed > source.size - at - length) throw corrupt()
            at += length + packed
        }
        return entries
    }

    /** The plain name, a zero byte, then instructions that turn it into UTF-16. */
    private fun name4(raw: ByteArray): String {
        val plain = raw.indexOf(0)
        if (plain < 0) return String(raw, Charsets.UTF_8)
        val name = StringBuilder()
        var at = plain + 1
        if (at >= raw.size) return String(raw, 0, plain, Charsets.UTF_8)
        val high = u8(raw, at++) shl 8
        var flags = 0
        var bits = 0
        while (at < raw.size && name.length < plain) {
            if (bits == 0) {
                flags = u8(raw, at++)
                bits = 8
            }
            bits -= 2
            when (flags shr bits and 3) {
                0 -> name.append(u8(raw, at++).toChar())
                1 -> name.append((u8(raw, at++) or high).toChar())
                2 -> name.append(uint16(raw, at).toChar()).also { at += 2 }
                else -> {
                    val code = u8(raw, at++)
                    val shift = if (code and 0x80 != 0) u8(raw, at++) else null
                    repeat((code and 0x7F) + 2) {
                        if (name.length < plain) {
                            val low = u8(raw, name.length)
                            name.append((if (shift == null) low else (low + shift and 0xFF) or high).toChar())
                        }
                    }
                }
            }
        }
        return name.toString()
    }

    // ------------------------------------------------------------ helpers

    private fun entry(
        name: String, data: Long, packed: Long, size: Long, stored: Boolean, crc: Long?, encrypted: Boolean, folder: Boolean,
        lock: ArchiveLock? = null,
    ) = ZipEntryInfo(if (folder) "$name/" else name, data, packed, size,
        if (stored) ZipEntryInfo.STORED else UNSUPPORTED_METHOD, crc, encrypted, atData = true, lock = lock)

    private fun room(entries: List<ZipEntryInfo>, maxEntries: Int) {
        if (entries.size >= maxEntries) throw tooMany()
    }

    /** Reads through one window, so neighbouring headers share a request. */
    private class Source(private val file: RemoteFile, val size: Long, private val cancel: ImportCancel?) {
        private var start = 0L
        private var window = ByteArray(0)
        private var requests = 0

        fun startsWith(signature: ByteArray) =
            size >= signature.size && read(0, signature.size).contentEquals(signature)

        fun read(at: Long, length: Int): ByteArray {
            if (at < 0 || length < 0 || length > size - at) throw corrupt()
            if (at < start || at + length > start + window.size) {
                if (++requests > MAX_REQUESTS) throw tooMany()
                val count = minOf(maxOf(length, WINDOW).toLong(), size - at).toInt()
                window = file.open(at, count.toLong(), cancel).use { it.readExactly(count) }
                start = at
            }
            val from = (at - start).toInt()
            return window.copyOfRange(from, from + length)
        }
    }

    /** Walks the variable-length numbers of a RAR 5 header. */
    private class Fields(private val data: ByteArray, var at: Int) {
        fun number(): Long {
            var value = 0L
            for (shift in 0..56 step 7) {
                val byte = u8(data, at++)
                value = value or ((byte and 0x7F).toLong() shl shift)
                if (byte and 0x80 == 0) return value
            }
            throw corrupt()
        }

        /** Reads the length of a record and gives where it ends, always ahead of here. */
        fun end(): Int {
            val length = number()
            // Compared without adding: a huge length would wrap around.
            if (length < 1 || length > data.size - at) throw corrupt()
            return at + length.toInt()
        }

        fun skip(count: Int): Int = at.also { at += count }

        fun bytes(length: Long): ByteArray {
            if (length !in 0..(data.size - at).toLong()) throw corrupt()
            return data.copyOfRange(at, at + length.toInt()).also { at += length.toInt() }
        }
    }

    private fun u8(data: ByteArray, at: Int) = data[at].toInt() and 0xFF
    private fun uint16(data: ByteArray, at: Int) = u8(data, at) or (u8(data, at + 1) shl 8)
    private fun uint32(data: ByteArray, at: Int) =
        ByteBuffer.wrap(data).order(ByteOrder.LITTLE_ENDIAN).getInt(at).toLong() and 0xFFFFFFFFL
    private fun tooMany() = ImportException(ImportException.UNSUPPORTED, "This .rar holds too many files")
    private fun corrupt() = ImportException(ImportException.CORRUPT, "Damaged .rar file")
}
