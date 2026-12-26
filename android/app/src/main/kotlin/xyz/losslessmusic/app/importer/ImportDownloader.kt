package xyz.losslessmusic.app.importer

import org.json.JSONObject
import java.io.DataInputStream
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile
import java.nio.file.FileAlreadyExistsException
import java.nio.file.Files
import java.util.zip.CRC32

/** Saves one imported song as it is, tags included, under `<output_dir>/<album folders>/`. */
internal class ImportDownloader(
    private val hosts: ImportHosts, private val retryDelayMs: Long = 2_000, private val archives: ImportArchives? = null,
) {
    private companion object {
        const val ATTEMPTS = 5
        const val MAX_COVER = 10 * 1024 * 1024
        val COVER_FILES = listOf("folder.jpg", "folder.png", "cover.jpg", "cover.png")
    }

    /** Answers in the shape of the engine's download result, so the worker treats both alike. */
    fun download(request: JSONObject, cancel: ImportCancel, onProgress: (Long, Long) -> Unit): JSONObject {
        var type = "import"
        var failure: String? = null
        return try {
            val source = request.getJSONObject("import_source")
            val file = open(source.getJSONObject("file"), onProgress)
            type = file.type
            val (path, existed) = save(request, source, file, cancel, onProgress)
            if (request.optBoolean("save_folder_cover")) saveCover(source, path.parentFile!!, cancel)
            JSONObject().put("success", true).put("file_path", path.path)
                .put("already_exists", existed).put("service", type)
        } catch (e: Exception) {
            val code = if (cancel.isCancelled) ImportException.CANCELLED else (e as? ImportException)?.code ?: "unknown"
            failure = code
            JSONObject().put("success", false).put("service", type)
                .put("error", e.message ?: e.javaClass.simpleName)
                .put("error_type", if (code == ImportException.CANCELLED) code else "import_$code")
        } finally {
            request.optJSONObject("import_source")?.optJSONObject("file")?.let { archives?.finished(it, failure) }
        }
    }

    private fun open(spec: JSONObject, onProgress: (Long, Long) -> Unit = { _, _ -> }) =
        archives?.open(spec, onProgress) ?: hosts.open(spec)

    private fun save(
        request: JSONObject, source: JSONObject, file: ImportFile, cancel: ImportCancel,
        onProgress: (Long, Long) -> Unit,
    ): Pair<File, Boolean> {
        val root = File(request.getString("output_dir"))
        require(root.isAbsolute) { "Download folder must be absolute" }
        val names = source.getString("path").split('/').filter { it.isNotBlank() }.map(TrackNames::safeName)
        val target = names.fold(root) { folder, name -> File(folder, name) }
        val folder = target.parentFile!!
        // safeName already removes "..": this also covers links inside the download folder.
        check(folder.canonicalFile.toPath().startsWith(root.canonicalFile.toPath())) { "Path leaves the download folder" }

        val size = retrying(cancel) { file.size(cancel) }
        if (target.isFile && target.length() == size) return target to true
        check(folder.isDirectory || folder.mkdirs() || folder.isDirectory) { "Could not create $folder" }

        val part = File(folder, ".${ImportFile.idOf(source.getJSONObject("file")).take(16)}.part")
        try {
            fetch(file, size, part, cancel, onProgress)
            return publish(part, target)
        } finally {
            part.delete()
        }
    }

    private fun fetch(file: ImportFile, size: Long, part: File, cancel: ImportCancel, onProgress: (Long, Long) -> Unit) {
        val crc = CRC32()
        var done = 0L
        RandomAccessFile(part, "rw").use { out ->
            out.setLength(0)
            onProgress(0, size)
            var before = -1L
            var failures = 0
            while (done < size) {
                // Only attempts that bring nothing count towards giving up.
                if (done > before) failures = 0
                before = done
                try {
                    file.open(done, cancel).use { input ->
                        val buffer = ByteArray(128 * 1024)
                        while (done < size) {
                            cancel.check()
                            val count = input.read(buffer, 0, minOf(buffer.size.toLong(), size - done).toInt())
                            if (count < 0) throw ImportException(ImportException.NETWORK, "Connection closed early")
                            try {
                                out.write(buffer, 0, count)
                            } catch (e: IOException) {
                                throw IllegalStateException("Could not write to storage: ${e.message}", e)
                            }
                            crc.update(buffer, 0, count)
                            done += count
                            onProgress(done, size)
                        }
                    }
                } catch (e: IOException) {
                    pause(e, ++failures, cancel)
                }
            }
        }
        if (!file.intact(crc.value)) {
            if (file.doubtfulPassword) throw ArchiveLock.wrongPassword()
            throw ImportException(ImportException.CORRUPT, "The file inside the .zip is damaged")
        }
    }

    private fun <T> retrying(cancel: ImportCancel, action: () -> T): T {
        var failures = 0
        while (true) {
            try {
                return action()
            } catch (e: IOException) {
                pause(e, ++failures, cancel)
            }
        }
    }

    /** Waits before the next attempt, or gives up when another one cannot help. */
    private fun pause(error: IOException, failures: Int, cancel: ImportCancel) {
        cancel.check()
        if (failures >= ATTEMPTS || (error is ImportException && !error.transient)) throw error
        val until = System.nanoTime() + retryDelayMs * failures * 1_000_000
        while (System.nanoTime() < until) {
            cancel.check()
            Thread.sleep(minOf(100, retryDelayMs))
        }
    }

    /** Never replaces a different file that already has this name. */
    private fun publish(part: File, target: File): Pair<File, Boolean> {
        for (number in 1..99) {
            val candidate = if (number == 1) target else
                File(target.parentFile, "${target.nameWithoutExtension} ($number).${target.extension}")
            try {
                Files.move(part.toPath(), candidate.toPath())
                return candidate to false
            } catch (_: FileAlreadyExistsException) {
                if (candidate.isFile && sameContent(part, candidate)) return candidate to true
            }
        }
        error("Too many files named ${target.name}")
    }

    private fun sameContent(part: File, candidate: File): Boolean {
        if (part.length() != candidate.length()) return false
        part.inputStream().use { source ->
            DataInputStream(candidate.inputStream()).use { existing ->
                val left = ByteArray(DEFAULT_BUFFER_SIZE)
                val right = ByteArray(DEFAULT_BUFFER_SIZE)
                while (true) {
                    val count = source.read(left)
                    if (count < 0) return existing.read() == -1
                    existing.readFully(right, 0, count)
                    for (i in 0 until count) if (left[i] != right[i]) return false
                }
            }
        }
    }

    private fun saveCover(source: JSONObject, folder: File, cancel: ImportCancel) {
        val spec = source.optJSONObject("cover") ?: return
        // Artwork is optional: the song is already saved.
        runCatching {
            if (COVER_FILES.any { File(folder, it).exists() }) return
            val bytes = open(spec).open(0, cancel).use { it.readAtMost(MAX_COVER + 1) }
            if (bytes.isEmpty() || bytes.size > MAX_COVER) return
            val name = if (source.optString("cover_ext") == "png") "folder.png" else "folder.jpg"
            val temp = File.createTempFile(".folder-cover-", ".tmp", folder)
            try {
                temp.writeBytes(bytes)
                Files.move(temp.toPath(), File(folder, name).toPath())
            } finally {
                temp.delete()
            }
        }
    }
}
