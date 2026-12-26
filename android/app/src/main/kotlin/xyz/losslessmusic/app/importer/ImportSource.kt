package xyz.losslessmusic.app.importer

import org.json.JSONObject
import java.io.InputStream
import java.security.MessageDigest

/** Opens the host files that import descriptions refer to. */
internal class ImportHosts(val http: ImportHttp = ImportHttp(), val endpoints: ImportEndpoints = ImportEndpoints()) {
    val transfers = TransferApi(http, endpoints)
    val folders = DriveFolders(http, endpoints)

    /** [spec] describes the host file: drive {id, resource_key, size} or transferit {xh, node, key, size}. */
    fun remote(spec: JSONObject): RemoteFile = when (val type = spec.optString("type")) {
        "drive" -> DriveFile(http, endpoints, spec.getString("id"),
            spec.optString("resource_key").ifEmpty { null }, spec.optLong("size", -1))
        "transferit" -> TransferFile(http, transfers, spec.getString("xh"), spec.getString("node"),
            spec.getString("key"), spec.getLong("size"))
        else -> throw ImportException(ImportException.UNSUPPORTED, "Unknown import source '$type'")
    }

    fun open(spec: JSONObject) = ImportFile(remote(spec), spec)
}

/**
 * One file to play or download: a host file, or an entry inside a .zip or .rar there.
 * The description is plain JSON so queued and failed downloads survive a restart.
 */
internal class ImportFile(private val remote: RemoteFile, spec: JSONObject) {
    private class Zip(val header: Long, val compressed: Long, val size: Long, val method: Int, val crc: Long?,
                      val lock: ArchiveLock?)

    private val zip = spec.optJSONObject("zip")?.let {
        Zip(it.getLong("offset"), it.getLong("compressed"), it.getLong("size"), it.getInt("method"),
            if (it.has("crc")) it.getLong("crc") else null, it.optJSONObject("lock")?.let(ArchiveLock::fromJson))
    }
    @Volatile private var dataOffset = zip?.header?.takeIf { spec.getJSONObject("zip").optBoolean("at_data") } ?: -1L

    val type: String = spec.optString("type")

    val password: String? = spec.optString("password").ifEmpty { null }
    @Volatile private var unlocked: UnlockedEntry? = null

    /** Whether content with this CRC-32 is what the archive holds. True for files outside of one. */
    fun intact(crc: Long): Boolean = zip?.crc == null || zip.crc == (unlocked?.storedCrc(crc) ?: crc)

    /** A failed check may come from a password that only looked right. */
    val doubtfulPassword: Boolean get() = unlocked?.weakCheck == true

    /** Fails when the password of an encrypted entry is missing or wrong. */
    fun unlock(cancel: ImportCancel? = null): UnlockedEntry? {
        val lock = zip?.lock ?: return null
        return unlocked ?: lock.unlock(
            password ?: throw ImportException(ImportException.LOCKED, "This archive needs a password"), zip.compressed,
        ) { offset, length -> remote.open(start(zip, cancel) + offset, length, cancel) }.also { unlocked = it }
    }

    private fun start(entry: Zip, cancel: ImportCancel?): Long = dataOffset.takeIf { it >= 0 }
        ?: RemoteZip.dataOffset(remote, entry.header, cancel).also { dataOffset = it }

    fun size(cancel: ImportCancel? = null): Long = zip?.size ?: remote.requireSize(cancel)

    fun open(offset: Long, cancel: ImportCancel? = null): InputStream {
        val entry = zip ?: return remote.open(offset, cancel = cancel)
        if (offset >= entry.size) return ByteArray(0).inputStream()
        val start = start(entry, cancel)
        val content = unlock(cancel)
        if (entry.method == ZipEntryInfo.STORED) {
            val left = (if (content == null) entry.compressed else entry.size) - offset
            return LimitedStream(content?.open(offset) ?: remote.open(start + offset, left, cancel), left)
        }
        // Compressed data has no entry points: unpack from the start and drop what comes before.
        val packed = LimitedStream(content?.open(0) ?: remote.open(start, entry.compressed, cancel),
            entry.lock?.contentSize(entry.compressed) ?: entry.compressed)
        val unpacked = LimitedStream(RawInflateStream(packed), entry.size)
        try {
            val buffer = ByteArray(64 * 1024)
            var left = offset
            while (left > 0) {
                cancel?.check()
                val count = unpacked.read(buffer, 0, minOf(buffer.size.toLong(), left).toInt())
                if (count < 0) throw ImportException(ImportException.NETWORK, "Connection closed early")
                left -= count
            }
            return unpacked
        } catch (e: Exception) {
            unpacked.close()
            throw e
        }
    }

    companion object {
        /** Stable id of the content a description points to. */
        fun idOf(spec: JSONObject): String {
            val zip = spec.optJSONObject("zip")
            val key = listOf(spec.optString("type"), spec.optString("id"), spec.optString("xh"),
                spec.optString("node"), zip?.optLong("offset", -1) ?: "").joinToString("|")
            return MessageDigest.getInstance("SHA-1").digest(key.toByteArray())
                .joinToString("") { "%02x".format(it) }
        }
    }
}
