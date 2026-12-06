package xyz.losslessmusic.app

import org.json.JSONObject
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.nio.file.Files
import java.nio.file.LinkOption

internal object FolderCoverWriter {
    private const val MAX_COVER_BYTES = 10 * 1024 * 1024
    private val coverNames = listOf("folder.jpg", "folder.png", "cover.jpg")

    fun maybeWrite(filePath: String, request: JSONObject) {
        if (!request.optBoolean("save_folder_cover") || request.isNull("cover_url")) return
        try {
            val output = File(request.getString("output_dir")).canonicalFile
            val song = File(filePath).canonicalFile
            if (!song.isFile || song.parentFile != output || coverExists(output)) return
            val url = URL(request.getString("cover_url"))
            if (url.protocol != "http" && url.protocol != "https") return
            val connection = url.openConnection() as HttpURLConnection
            try {
                connection.connectTimeout = 10_000
                connection.readTimeout = 10_000
                if (connection.responseCode != 200 || connection.contentLengthLong > MAX_COVER_BYTES) return
                val extension = when (connection.contentType?.substringBefore(';')?.trim()?.lowercase()) {
                    "image/jpeg" -> "jpg"
                    "image/png" -> "png"
                    else -> return
                }
                val temp = File.createTempFile(".folder-cover-", ".tmp", output)
                try {
                    var size = 0
                    connection.inputStream.use { input ->
                        temp.outputStream().use { out ->
                            val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                            while (true) {
                                val count = input.read(buffer)
                                if (count < 0) break
                                size += count
                                if (size > MAX_COVER_BYTES) return
                                out.write(buffer, 0, count)
                            }
                        }
                    }
                    synchronized(this) {
                        if (size > 0 && !coverExists(output)) {
                            Files.move(temp.toPath(), File(output, "folder.$extension").toPath())
                        }
                    }
                } finally {
                    temp.delete()
                }
            } finally {
                connection.disconnect()
            }
        } catch (_: Exception) {
            // Artwork is optional.
        }
    }

    private fun coverExists(dir: File): Boolean = coverNames.any {
        Files.exists(File(dir, it).toPath(), LinkOption.NOFOLLOW_LINKS)
    }
}
