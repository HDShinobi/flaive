package xyz.losslessmusic.app.importer

import org.json.JSONObject
import java.io.FilterInputStream
import java.io.InputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.Base64
import javax.crypto.Cipher
import javax.crypto.CipherInputStream
import javax.crypto.Mac
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/** Encrypted bytes of an archive entry, by position within the entry. */
internal typealias LockedBytes = (offset: Long, length: Long) -> InputStream

/** How one archive entry is encrypted. Kept in the entry's description, without the password. */
internal sealed interface ArchiveLock {
    fun toJson(): JSONObject

    /** How much of [packed] bytes is content rather than salt, checks or padding. */
    fun contentSize(packed: Long): Long = packed

    /** Checks the password as far as the format allows before any content is read. */
    fun unlock(password: String, packed: Long, read: LockedBytes): UnlockedEntry

    companion object {
        fun fromJson(json: JSONObject): ArchiveLock = when (val type = json.getString("type")) {
            "zip-aes" -> ZipAesLock(json.getInt("strength"))
            "zip-legacy" -> ZipLegacyLock(json.getInt("check"))
            "rar5" -> Rar5Lock(Rar5Lock.Key(bytes(json, "salt")!!, json.getInt("count"), bytes(json, "check")),
                bytes(json, "iv")!!, json.getBoolean("keyed_crc"))
            else -> throw ImportException(ImportException.UNSUPPORTED, "Unknown encryption '$type'")
        }

        internal fun text(bytes: ByteArray): String = Base64.getEncoder().encodeToString(bytes)
        private fun bytes(json: JSONObject, name: String): ByteArray? =
            json.optString(name).ifEmpty { null }?.let { Base64.getDecoder().decode(it) }

        internal fun wrongPassword() = ImportException(ImportException.WRONG_PASSWORD, "Wrong password for this archive")
    }
}

internal interface UnlockedEntry {
    /** Decrypted content from [offset] on. */
    fun open(offset: Long): InputStream

    /** What the archive would store as checksum for content whose CRC-32 is [crc]. */
    fun storedCrc(crc: Long): Long = crc

    /** The password check lets one in 256 wrong passwords pass, so damage may just as well mean a wrong one. */
    val weakCheck: Boolean get() = false
}

/** PBKDF2 of one block, with the state after each of the rising iteration counts in [marks]. */
private fun pbkdf2Block(algorithm: String, password: ByteArray, salt: ByteArray, block: Int, marks: List<Int>): List<ByteArray> {
    val mac = Mac.getInstance(algorithm).apply { init(SecretKeySpec(password, algorithm)) }
    mac.update(salt)
    var last = mac.doFinal(ByteBuffer.allocate(4).putInt(block).array())
    val sum = last.copyOf()
    val out = ArrayList<ByteArray>()
    for (count in 1..marks.last()) {
        if (count > 1) {
            last = mac.doFinal(last)
            for (i in sum.indices) sum[i] = (sum[i].toInt() xor last[i].toInt()).toByte()
        }
        if (count in marks) out += sum.copyOf()
    }
    return out
}

// ---------------------------------------------------------------- .zip, WinZip AES

internal class ZipAesLock(private val strength: Int) : ArchiveLock {
    private companion object {
        const val VERIFIER = 2
        const val MAC = 10
        const val ITERATIONS = 1000
    }

    private val keySize = when (strength) {
        1 -> 16
        2 -> 24
        3 -> 32
        else -> throw ImportException(ImportException.UNSUPPORTED, "Unknown .zip encryption")
    }
    private val saltSize = keySize / 2

    override fun toJson(): JSONObject = JSONObject().put("type", "zip-aes").put("strength", strength)

    override fun contentSize(packed: Long) = packed - saltSize - VERIFIER - MAC

    override fun unlock(password: String, packed: Long, read: LockedBytes): UnlockedEntry {
        val size = contentSize(packed)
        if (size < 0) throw ImportException(ImportException.CORRUPT, "Damaged .zip entry")
        val head = read(0, (saltSize + VERIFIER).toLong()).use { it.readExactly(saltSize + VERIFIER) }
        val salt = head.copyOf(saltSize)
        val needed = 2 * keySize + VERIFIER
        val derived = (1..(needed + 19) / 20).map {
            pbkdf2Block("HmacSHA1", password.toByteArray(), salt, it, listOf(ITERATIONS))[0]
        }.reduce(ByteArray::plus)
        if (!derived.copyOfRange(2 * keySize, needed).contentEquals(head.copyOfRange(saltSize, head.size))) {
            throw ArchiveLock.wrongPassword()
        }
        val start = (saltSize + VERIFIER).toLong()
        return object : UnlockedEntry {
            override fun open(offset: Long): InputStream {
                // The closing code covers everything, so it can only be checked on a full read.
                val mac = if (offset > 0) null else Mac.getInstance("HmacSHA1").apply {
                    init(SecretKeySpec(derived, keySize, keySize, "HmacSHA1"))
                }
                val length = size - offset + if (mac != null) MAC else 0
                return Stream(read(start + offset, length), SecretKeySpec(derived, 0, keySize, "AES"), offset, size, mac)
            }
        }
    }

    /** AES in counter mode with the counter's lowest byte first, which the platform does not offer. */
    private class Stream(source: InputStream, key: SecretKeySpec, private var at: Long, private val size: Long,
                         private val mac: Mac?) : FilterInputStream(source) {
        private val cipher = Cipher.getInstance("AES/ECB/NoPadding").apply { init(Cipher.ENCRYPT_MODE, key) }
        private val counters = ByteBuffer.allocate(64 * 1024).order(ByteOrder.LITTLE_ENDIAN)
        private var pad = ByteArray(0)
        private var padStart = 0L

        override fun read(): Int {
            val one = ByteArray(1)
            return if (read(one, 0, 1) < 0) -1 else one[0].toInt() and 0xFF
        }

        override fun read(buffer: ByteArray, offset: Int, length: Int): Int {
            if (length == 0) return 0
            if (at >= size) return -1
            val count = `in`.read(buffer, offset, minOf(length.toLong(), size - at).toInt())
            if (count <= 0) return count
            mac?.update(buffer, offset, count)
            for (i in offset until offset + count) {
                if (at !in padStart until padStart + pad.size) fill()
                buffer[i] = (buffer[i].toInt() xor pad[(at - padStart).toInt()].toInt()).toByte()
                at++
            }
            if (at == size && mac != null && !mac.doFinal().copyOf(MAC).contentEquals(`in`.readExactly(MAC))) {
                throw ImportException(ImportException.CORRUPT, "The file inside the .zip is damaged")
            }
            return count
        }

        private fun fill() {
            padStart = at / 16 * 16
            counters.clear()
            var block = at / 16 + 1
            while (counters.hasRemaining()) counters.putLong(block++).putLong(0)
            pad = cipher.doFinal(counters.array())
        }

        override fun skip(count: Long): Long = readAtMost(minOf(count, 64 * 1024).toInt()).size.toLong()
        override fun markSupported() = false
    }
}

// ---------------------------------------------------------------- .zip, the original encryption

/** [check] is the byte that the decrypted start of the entry must end with. */
internal class ZipLegacyLock(private val check: Int) : ArchiveLock {
    private companion object {
        const val HEAD = 12
        val TABLE = IntArray(256) { index ->
            var value = index
            repeat(8) { value = if (value and 1 != 0) (value ushr 1) xor 0xEDB88320.toInt() else value ushr 1 }
            value
        }
    }

    private class Keys(password: ByteArray) {
        private var a = 0x12345678
        private var b = 0x23456789
        private var c = 0x34567890

        init {
            password.forEach { update(it.toInt()) }
        }

        private fun crc(value: Int, byte: Int) = (value ushr 8) xor TABLE[(value xor byte) and 0xFF]

        private fun update(plain: Int) {
            a = crc(a, plain)
            b = (b + (a and 0xFF)) * 134775813 + 1
            c = crc(c, b ushr 24)
        }

        fun decrypt(buffer: ByteArray, offset: Int, count: Int) {
            for (i in offset until offset + count) {
                val mix = (c or 2) and 0xFFFF
                val plain = (buffer[i].toInt() xor ((mix * (mix xor 1)) ushr 8)) and 0xFF
                update(plain)
                buffer[i] = plain.toByte()
            }
        }
    }

    override fun toJson(): JSONObject = JSONObject().put("type", "zip-legacy").put("check", check)

    override fun contentSize(packed: Long) = packed - HEAD

    override fun unlock(password: String, packed: Long, read: LockedBytes): UnlockedEntry {
        if (packed < HEAD) throw ImportException(ImportException.CORRUPT, "Damaged .zip entry")
        read(0, HEAD.toLong()).use { start(it, password) }
        return object : UnlockedEntry {
            override val weakCheck get() = true

            // Every byte depends on all before it.
            override fun open(offset: Long): InputStream {
                val source = read(0, packed)
                try {
                    val keys = start(source, password)
                    return skipping(object : FilterInputStream(source) {
                        override fun read(): Int {
                            val one = ByteArray(1)
                            return if (read(one, 0, 1) < 0) -1 else one[0].toInt() and 0xFF
                        }
                        override fun read(buffer: ByteArray, offset: Int, length: Int): Int =
                            `in`.read(buffer, offset, length).also { if (it > 0) keys.decrypt(buffer, offset, it) }
                        override fun skip(count: Long): Long = readAtMost(minOf(count, 64 * 1024).toInt()).size.toLong()
                        override fun markSupported() = false
                    }, offset)
                } catch (e: Exception) {
                    source.close()
                    throw e
                }
            }
        }
    }

    private fun start(source: InputStream, password: String): Keys {
        val keys = Keys(password.toByteArray())
        val head = source.readExactly(HEAD)
        keys.decrypt(head, 0, HEAD)
        if (head[HEAD - 1].toInt() and 0xFF != check) throw ArchiveLock.wrongPassword()
        return keys
    }
}

// ---------------------------------------------------------------- .rar, version 5

internal class Rar5Lock(private val key: Key, private val iv: ByteArray, private val keyedCrc: Boolean) : ArchiveLock {
    class Secrets(val aes: SecretKeySpec, val crc: ByteArray)

    /** What a password is turned into keys with. [check] tells a wrong password; some archives leave it out. */
    class Key(val salt: ByteArray, val count: Int, val check: ByteArray?) {
        companion object {
            /** WinRAR uses 15; each step doubles the work, and a hostile file could ask for hours of it. */
            private const val MAX_COUNT = 20
            private const val MAX_KEPT = 8
            // All files of an archive normally share one key, which takes noticeable time to compute.
            private val kept = object : LinkedHashMap<String, List<ByteArray>>() {
                override fun removeEldestEntry(eldest: Map.Entry<String, List<ByteArray>>) = size > MAX_KEPT
            }
        }

        fun secrets(password: String): Secrets {
            if (count > MAX_COUNT) throw ImportException(ImportException.UNSUPPORTED, "Unknown .rar encryption")
            val rounds = 1 shl count
            val (aes, crc, proof) = synchronized(kept) {
                kept.getOrPut("$count ${ArchiveLock.text(salt)} $password") {
                    pbkdf2Block("HmacSHA256", password.toByteArray(), salt, 1, listOf(rounds, rounds + 16, rounds + 32))
                }
            }
            if (check != null) {
                val folded = ByteArray(8)
                proof.forEachIndexed { i, byte -> folded[i % 8] = (folded[i % 8].toInt() xor byte.toInt()).toByte() }
                if (!folded.contentEquals(check.copyOf(8))) throw ArchiveLock.wrongPassword()
            }
            return Secrets(SecretKeySpec(aes, "AES"), crc)
        }
    }

    override fun toJson(): JSONObject = JSONObject().put("type", "rar5").put("salt", ArchiveLock.text(key.salt))
        .put("iv", ArchiveLock.text(iv)).put("count", key.count).put("keyed_crc", keyedCrc)
        .apply { key.check?.let { put("check", ArchiveLock.text(it)) } }

    override fun unlock(password: String, packed: Long, read: LockedBytes): UnlockedEntry {
        val secrets = key.secrets(password)
        return object : UnlockedEntry {
            override fun open(offset: Long): InputStream {
                val block = offset / 16 * 16
                // Each block is chained to the encrypted one before it.
                val source = read(maxOf(0, block - 16), packed - maxOf(0, block - 16))
                try {
                    val before = if (block == 0L) iv else source.readExactly(16)
                    return skipping(CipherInputStream(source, cipher(secrets.aes, before)), offset - block)
                } catch (e: Exception) {
                    source.close()
                    throw e
                }
            }

            override fun storedCrc(crc: Long): Long {
                if (!keyedCrc) return crc
                val mac = Mac.getInstance("HmacSHA256").apply { init(SecretKeySpec(secrets.crc, "HmacSHA256")) }
                val words = ByteBuffer.wrap(mac.doFinal(ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN)
                    .putInt(crc.toInt()).array())).order(ByteOrder.LITTLE_ENDIAN).asIntBuffer()
                var folded = 0
                while (words.hasRemaining()) folded = folded xor words.get()
                return folded.toLong() and 0xFFFFFFFFL
            }

            override val weakCheck get() = key.check == null
        }
    }

    companion object {
        fun cipher(key: SecretKeySpec, iv: ByteArray): Cipher =
            Cipher.getInstance("AES/CBC/NoPadding").apply { init(Cipher.DECRYPT_MODE, key, IvParameterSpec(iv)) }
    }
}

private fun skipping(stream: InputStream, count: Long): InputStream {
    var left = count
    while (left > 0) {
        val read = stream.readAtMost(minOf(left, 64 * 1024).toInt()).size
        if (read == 0) throw ImportException(ImportException.NETWORK, "Connection closed early")
        left -= read
    }
    return stream
}
