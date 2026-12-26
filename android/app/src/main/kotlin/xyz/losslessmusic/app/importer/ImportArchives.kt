package xyz.losslessmusic.app.importer

import org.json.JSONObject
import java.io.File
import java.io.FileInputStream
import java.io.IOException
import java.io.InputStream
import java.io.RandomAccessFile
import java.util.concurrent.TimeUnit
import java.util.concurrent.locks.ReentrantLock

/**
 * Fetches a .zip or .rar once when a run wants most of it, and unpacks its songs from the local copy.
 * Hosts count every request against a file, so an album must not cost one or two per song.
 */
internal class ImportArchives(
    private val hosts: ImportHosts, private val root: File, private val retryDelayMs: Long = 2_000,
    private val freeSpace: () -> Long = { root.usableSpace },
) {
    private companion object {
        const val MIN_SONGS = 3
        /** So many songs are worth the whole archive, however large the rest of it is. */
        const val MANY_SONGS = 10
        const val ATTEMPTS = 5
        const val SPARE = 100L * 1024 * 1024
        const val KEEP_MS = 24 * 60 * 60 * 1000L
    }

    private inner class Archive(val spec: JSONObject, var songsLeft: Int, val unpacked: Long) {
        val id = ImportFile.idOf(spec)
        val size = spec.getLong("size")
        val complete = File(root, id)
        val part = File(root, "$id.part")
        val lock = ReentrantLock()
        @Volatile var received = 0L
        /** Set once fetching is hopeless, so the other songs do not ask the host again. */
        @Volatile var failure: ImportException? = null
        var keep = false
    }

    private val archives = HashMap<String, Archive>()

    /** Decides which archives of a new run are fetched whole. [sources] are the songs' import descriptions. */
    @Synchronized fun plan(sources: List<JSONObject>) {
        archives.clear()
        removeStale()
        sources.mapNotNull { it.optJSONObject("file") }
            .filter { it.has("zip") && it.optLong("size", -1) > 0 }
            .groupBy { ImportFile.idOf(archiveOf(it)) }
            .forEach { (id, songs) ->
                val archive = Archive(archiveOf(songs[0]), songs.size, total(songs, "size"))
                val wanted = total(songs, "compressed")
                val worthIt = songs.size >= MANY_SONGS || songs.size >= MIN_SONGS && wanted >= archive.size / 2
                if (worthIt || archive.complete.isFile) archives[id] = archive
            }
    }

    /** The song [spec] describes, from the local copy when its archive is fetched whole. */
    fun open(spec: JSONObject, onProgress: (Long, Long) -> Unit): ImportFile {
        val archive = find(spec) ?: return hosts.open(spec)
        return ImportFile(object : RemoteFile {
            override val size get() = archive.size
            override fun open(offset: Long, length: Long, cancel: ImportCancel?): InputStream {
                fetch(archive, cancel, onProgress)
                val stream = FileInputStream(archive.complete)
                stream.channel.position(offset)
                return if (length > 0) LimitedStream(stream, length) else stream
            }
        }, spec)
    }

    /** Removes the archive after its last song. It stays when a song still needs it, e.g. for lack of space. */
    @Synchronized fun finished(spec: JSONObject, errorCode: String?) {
        val archive = find(spec) ?: return
        // Unpacking a damaged copy again cannot help; fetching a new one might.
        if (errorCode != null && errorCode != ImportException.CORRUPT) archive.keep = true
        if (--archive.songsLeft == 0 && !archive.keep) {
            archive.complete.delete()
            archive.part.delete()
        }
    }

    /** Leftovers of cancelled or failed runs. Running downloads keep their files fresh. */
    fun removeStale() {
        val limit = System.currentTimeMillis() - KEEP_MS
        root.listFiles()?.forEach { if (it.lastModified() < limit) it.delete() }
    }

    @Synchronized private fun find(spec: JSONObject): Archive? =
        if (spec.has("zip")) archives[ImportFile.idOf(archiveOf(spec))] else null

    private fun archiveOf(spec: JSONObject) = JSONObject(spec.toString()).apply { remove("zip") }

    /** Returns once the local copy is complete. Songs of one archive wait here for the first of them. */
    private fun fetch(archive: Archive, cancel: ImportCancel?, onProgress: (Long, Long) -> Unit) {
        while (!archive.lock.tryLock(200, TimeUnit.MILLISECONDS)) {
            cancel?.check()
            if (archive.received > 0) onProgress(archive.received, archive.size)
        }
        try {
            cancel?.check()
            if (archive.complete.isFile) return
            archive.failure?.let { throw it }
            try {
                receive(archive, cancel, onProgress)
            } catch (e: ImportException) {
                if (e.code != ImportException.CANCELLED) {
                    archive.failure = ImportException(e.code, e.message.orEmpty(), e, settled = true)
                }
                throw archive.failure ?: e
            }
        } finally {
            archive.lock.unlock()
        }
    }

    private fun receive(archive: Archive, cancel: ImportCancel?, onProgress: (Long, Long) -> Unit) {
        root.mkdirs()
        val remote = hosts.remote(archive.spec)
        RandomAccessFile(archive.part, "rw").use { out ->
            if (out.length() > archive.size) out.setLength(0)
            var done = out.length()
            val needed = add(add(archive.size - done, archive.unpacked), SPARE)
            if (freeSpace() < needed) {
                throw ImportException(ImportException.STORAGE, "Not enough free space: ${needed / 1_048_576} MB needed")
            }
            out.seek(done)
            var failures = 0
            val buffer = ByteArray(128 * 1024)
            while (done < archive.size) {
                val before = done
                try {
                    remote.open(done, cancel = cancel).use { input ->
                        if (remote.size != archive.size) {
                            out.setLength(0)
                            throw ImportException(ImportException.CORRUPT, "The archive changed, open the link again")
                        }
                        while (done < archive.size) {
                            cancel?.check()
                            val count = input.read(buffer, 0, minOf(buffer.size.toLong(), archive.size - done).toInt())
                            if (count < 0) throw ImportException(ImportException.NETWORK, "Connection closed early")
                            try {
                                out.write(buffer, 0, count)
                            } catch (e: IOException) {
                                runCatching { out.setLength(0) } // give the space back
                                throw ImportException(ImportException.STORAGE, "Could not write to storage: ${e.message}", e)
                            }
                            done += count
                            archive.received = done
                            onProgress(done, archive.size)
                        }
                    }
                } catch (e: IOException) {
                    cancel?.check()
                    // Only attempts that bring nothing count towards giving up.
                    if (done > before) failures = 0
                    if (e is ImportException && !e.transient) throw e
                    if (++failures >= ATTEMPTS) {
                        throw e as? ImportException ?: ImportException(ImportException.NETWORK, "Network error: ${e.message}", e)
                    }
                    pause(retryDelayMs * failures, cancel)
                }
            }
        }
        if (!archive.part.renameTo(archive.complete)) {
            throw ImportException(ImportException.STORAGE, "Could not keep the downloaded archive")
        }
    }

    private fun total(songs: List<JSONObject>, field: String) =
        songs.fold(0L) { sum, song -> add(sum, song.getJSONObject("zip").getLong(field)) }

    /** Archives state their own sizes, so a sum must not wrap around and pass for a small one. */
    private fun add(a: Long, b: Long) = if (a > Long.MAX_VALUE - b) Long.MAX_VALUE else a + b

    private fun pause(milliseconds: Long, cancel: ImportCancel?) {
        val until = System.nanoTime() + milliseconds * 1_000_000
        while (System.nanoTime() < until) {
            cancel?.check()
            Thread.sleep(minOf(100, milliseconds))
        }
    }
}
