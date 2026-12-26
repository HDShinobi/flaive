package xyz.losslessmusic.app.importer

import org.junit.Assert.*
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.zip.CRC32
import kotlin.random.Random

/** Archives are written here byte by byte from the published format descriptions. */
class RemoteRarTest {
    private class Memory(private val bytes: ByteArray) : RemoteFile {
        var requests = 0
        override val size get() = bytes.size.toLong()
        override fun open(offset: Long, length: Long, cancel: ImportCancel?): InputStream {
            requests++
            val end = if (length < 0) bytes.size else minOf(bytes.size.toLong(), offset + length).toInt()
            return bytes.copyOfRange(offset.toInt(), end).inputStream()
        }
    }

    private val song = Random(1).nextBytes(200_000)

    private fun crc(bytes: ByteArray) = CRC32().apply { update(bytes) }.value.toInt()
    private fun le(size: Int, fill: ByteBuffer.() -> Unit): ByteArray =
        ByteBuffer.allocate(size).order(ByteOrder.LITTLE_ENDIAN).apply(fill).array()

    // RAR 5

    private fun number(value: Long): ByteArray {
        val out = ByteArrayOutputStream()
        var left = value
        do {
            val more = left shr 7 != 0L
            out.write((left and 0x7F).toInt() or if (more) 0x80 else 0)
            left = left shr 7
        } while (more)
        return out.toByteArray()
    }

    private fun block5(type: Long, flags: Long, body: ByteArray, extra: ByteArray = ByteArray(0), data: ByteArray? = null): ByteArray {
        var all = flags
        if (extra.isNotEmpty()) all = all or 1
        if (data != null) all = all or 2
        var header = number(type) + number(all)
        if (extra.isNotEmpty()) header += number(extra.size.toLong())
        if (data != null) header += number(data.size.toLong())
        header += body + extra
        val sized = number(header.size.toLong()) + header
        return le(4) { putInt(crc(sized)) } + sized + (data ?: ByteArray(0))
    }

    private fun file5(
        name: String, data: ByteArray, method: Long = 0, size: Int = data.size, blockFlags: Long = 0,
        fileFlags: Long = 4, extra: ByteArray = ByteArray(0),
    ) = block5(2, blockFlags, number(fileFlags) + number(size.toLong()) + number(0x20) +
        (if (fileFlags and 4 != 0L) le(4) { putInt(crc(data)) } else ByteArray(0)) +
        number(method shl 7) + number(0) + number(name.toByteArray().size.toLong()) + name.toByteArray(), extra, data)

    private fun rar5(vararg blocks: ByteArray) = byteArrayOf(0x52, 0x61, 0x72, 0x21, 0x1A, 7, 1, 0) +
        block5(1, 0, number(0)) + blocks.fold(ByteArray(0)) { all, one -> all + one } + block5(5, 0, number(0))

    @Test fun `RAR 5 lists stored files and marks the rest unreadable`() {
        val archive = rar5(
            file5("Album/01 - Trống Cơm.flac", song), file5("Album/02.flac", song, method = 3, size = 300_000),
            file5("Album/03.flac", song, extra = number(2) + number(1) + number(0)),
            file5("Album/04.flac", song, blockFlags = 0x10), file5("Album/05.flac", song, fileFlags = 0),
            file5("Album", ByteArray(0), fileFlags = 1),
        )
        val file = Memory(archive)
        val entries = RemoteRar.list(file)
        assertEquals(listOf("Album/01 - Trống Cơm.flac", "Album/02.flac", "Album/03.flac", "Album/04.flac", "Album/05.flac", "Album/"),
            entries.map { it.name })
        assertEquals(listOf(true, false, false, false, true), entries.take(5).map { it.readable })
        val first = entries[0]
        assertArrayEquals(song, archive.copyOfRange(first.headerOffset.toInt(), (first.headerOffset + first.size).toInt()))
        assertEquals(crc(song).toLong() and 0xFFFFFFFFL, first.crc)
        assertNull(entries[4].crc)
        assertTrue("${file.requests} requests", file.requests <= 7)
    }

    @Test fun `RAR 5 asks for one key only`() {
        val lock = block5(4, 0, number(0) + number(0) + ByteArray(17)) // version, flags, count, salt
        val iv = ByteArray(16)
        val aes = Rar5Lock.Key(ByteArray(16), 0, null).secrets("x").aes
        fun hidden(block: ByteArray) = iv + javax.crypto.Cipher.getInstance("AES/CBC/NoPadding").run {
            init(javax.crypto.Cipher.ENCRYPT_MODE, aes, javax.crypto.spec.IvParameterSpec(iv))
            doFinal(block.copyOf((block.size + 15) / 16 * 16))
        }
        val start = byteArrayOf(0x52, 0x61, 0x72, 0x21, 0x1A, 7, 1, 0) + lock
        val end = hidden(block5(5, 0, number(0)))
        assertEquals(0, RemoteRar.list(Memory(start + end), password = "x").size)
        val again = assertThrows(ImportException::class.java) { RemoteRar.list(Memory(start + hidden(lock) + end), password = "x") }
        assertEquals(ImportException.CORRUPT, again.code)
    }

    @Test fun `RAR 5 refuses passwords, damage, and too many files`() {
        fun code(bytes: ByteArray, limit: Int = 100) =
            assertThrows(ImportException::class.java) { RemoteRar.list(Memory(bytes), maxEntries = limit) }.code
        assertEquals(ImportException.LOCKED, code(rar5(block5(4, 0, number(0)))))
        val good = rar5(file5("a.mp3", song), file5("b.mp3", song))
        assertEquals(ImportException.UNSUPPORTED, code(good, limit = 1))
        assertEquals(ImportException.CORRUPT, code(good.clone().also { it[30] = (it[30] + 1).toByte() }))
        assertEquals(ImportException.CORRUPT, code(good.copyOf(100_000)))
        assertEquals(ImportException.CORRUPT, code(ByteArray(50)))
        // A length that runs past the end, or back to where the walk came from, must not loop.
        assertEquals(ImportException.CORRUPT, code(rar5(block5(3, 2, number(-1L ushr 2)))))
    }

    @Test(timeout = 20_000) fun `RAR 5 survives lengths and names made to exhaust it`() {
        fun code(bytes: ByteArray) =
            assertThrows(ImportException::class.java) { RemoteRar.list(Memory(bytes)) }.code
        for (length in listOf(Long.MAX_VALUE - 8, Long.MAX_VALUE, Int.MAX_VALUE.toLong(), 0L)) {
            val record = number(length) + number(2)
            assertEquals(ImportException.CORRUPT, code(rar5(file5("a.mp3", song, extra = record))))
            // The main header's records only help find copies, so they are ignored when damaged.
            val archive = byteArrayOf(0x52, 0x61, 0x72, 0x21, 0x1A, 7, 1, 0) + block5(1, 0, number(0), record) +
                file5("a.mp3", song) + block5(5, 0, number(0))
            assertEquals(1, RemoteRar.list(Memory(archive)).size)
        }
        assertEquals(ImportException.CORRUPT, code(rar5(file5("a".repeat(70_000), ByteArray(0)))))
        val heavy = file5("a".repeat(65_000), ByteArray(0))
        assertEquals(ImportException.UNSUPPORTED, code(rar5(*Array(600) { heavy })))
    }

    @Test fun `RAR 5 needs few requests when headers are copied to the end`() {
        val files = List(10) { file5("$it.flac", song) }
        fun build(damage: Boolean, overlap: Boolean = false): ByteArray {
            // The distance has a fixed width here, so the main header keeps its size.
            fun main(distance: Int) = block5(1, 0, number(0), number(5) + number(1) + number(1) +
                byteArrayOf((distance and 127 or 128).toByte(), (distance shr 7 and 127 or 128).toByte(), (distance shr 14).toByte()))
            val small = files.map { it.copyOf(it.size - song.size) }
            val mainSize = main(0).size
            val block = 8 + mainSize + files.sumOf { it.size }
            var at = 8 + mainSize
            var copies = ByteArray(0)
            for (i in files.indices) {
                val body = number(0) + number((block - at).toLong()) + number(small[i].size.toLong() + if (overlap) 1 else 0) +
                    small[i].clone().also { if (damage) it[6] = (it[6] + 1).toByte() }
                copies += ByteArray(4) + number(body.size.toLong()) + body
                at += files[i].size
            }
            return byteArrayOf(0x52, 0x61, 0x72, 0x21, 0x1A, 7, 1, 0) + main(block - 8) +
                files.fold(ByteArray(0)) { all, one -> all + one } +
                block5(3, 0, number(0) + number(copies.size.toLong()) + number(0) + number(0) + number(0) +
                    number(2) + "QO".toByteArray(), data = copies) + block5(5, 0, number(0))
        }
        val quick = Memory(build(damage = false))
        val slow = Memory(build(damage = true))
        assertEquals(10, RemoteRar.list(quick).size)
        assertTrue("${quick.requests} requests", quick.requests <= 3)
        assertEquals(RemoteRar.list(quick), RemoteRar.list(slow))
        assertTrue("${slow.requests} requests", slow.requests >= 10)
        // Copies reaching into the next record are not taken.
        val greedy = Memory(build(damage = false, overlap = true))
        assertEquals(RemoteRar.list(quick), RemoteRar.list(greedy))
        assertTrue("${greedy.requests} requests", greedy.requests >= 10)
    }

    // RAR 4

    private fun file4(name: ByteArray, data: ByteArray, method: Int = 0x30, flags: Int = 0): ByteArray =
        le(32 + name.size) {
            putShort(0).put(0x74).putShort((0x8000 or flags).toShort()).putShort((32 + name.size).toShort())
            putInt(data.size).putInt(data.size).put(2).putInt(crc(data)).putInt(0).put(20).put(method.toByte())
            putShort(name.size.toShort()).putInt(0x20).put(name)
        } + data

    private fun rar4(mainFlags: Int, vararg files: ByteArray) = byteArrayOf(0x52, 0x61, 0x72, 0x21, 0x1A, 7, 0) +
        le(13) { putShort(0).put(0x73).putShort(mainFlags.toShort()).putShort(13) } +
        files.fold(ByteArray(0)) { all, one -> all + one } +
        le(7) { putShort(0).put(0x7B).putShort(0x4000).putShort(7) }

    @Test fun `RAR 4 lists stored files, with names in Unicode`() {
        // "Cơm.mp3": C as is, "ơ" in full, then the rest copied from the plain name.
        val unicode = "Com.mp3".toByteArray() + byteArrayOf(0, 1, 0b00_01_11_00, 'C'.code.toByte(), 0xA1.toByte(), 3)
        val archive = rar4(0, file4(unicode, song, flags = 0x200), file4("A\\02.mp3".toByteArray(), song, method = 0x33),
            file4("03.mp3".toByteArray(), song, flags = 0x04))
        val entries = RemoteRar.list(Memory(archive))
        assertEquals(listOf("Cơm.mp3", "A\\02.mp3", "03.mp3"), entries.map { it.name })
        assertEquals(listOf(true, false, false), entries.map { it.readable })
        assertArrayEquals(song, archive.copyOfRange(entries[0].headerOffset.toInt(), (entries[0].headerOffset + song.size).toInt()))
        assertEquals(ImportException.UNSUPPORTED,
            assertThrows(ImportException::class.java) { RemoteRar.list(Memory(rar4(0x80))) }.code)
    }
}
