package xyz.losslessmusic.app

import android.content.Context
import android.util.Log
import com.antonkarpenko.ffmpegkit.FFmpegKit
import com.antonkarpenko.ffmpegkit.FFprobeKit
import com.antonkarpenko.ffmpegkit.ReturnCode
import org.json.JSONObject
import xyz.losslessmusic.app.engine.Engines
import java.io.File
import java.io.IOException
import java.nio.file.Files
import java.nio.file.StandardCopyOption
import java.net.HttpURLConnection
import java.net.URL
import java.util.Base64

/**
 * Tags NON-FLAC downloads (Opus/M4A/MP3) with metadata, cover art, and
 * lyrics, using FFmpegKit's native Android classes directly (no Flutter
 * engine dependency, so this works from the background download service).
 * FLAC is tagged natively in the engine, so this is only invoked for lossy
 * formats.
 */
object NonFlacMetadataEmbedder {
    private const val TAG = "NonFlacMetadataEmbedder"

    internal fun withResultCover(requestJson: String, result: JSONObject): String {
        val request = JSONObject(requestJson)
        val cover = result.optString("cover_url", "").trim()
        if ((request.isNull("cover_url") || request.optString("cover_url").isBlank()) &&
            !result.isNull("cover_url") && cover.isNotEmpty()) {
            request.put("cover_url", cover)
            return request.toString()
        }
        return requestJson
    }

    fun isEmbeddable(filePath: String): Boolean {
        val ext = extOf(filePath)
        return ext == "opus" || ext == "m4a" || ext == "mp3" || ext == "ogg"
    }

    private fun extOf(path: String): String {
        val dot = path.lastIndexOf('.')
        if (dot < 0 || dot == path.length - 1) return ""
        return path.substring(dot + 1).lowercase()
    }

    fun embed(context: Context, filePath: String, requestJson: String) {
        val request = try { JSONObject(requestJson) } catch (_: Exception) { return }
        if (!request.optBoolean("embed_metadata", true)) return
        if (!File(filePath).exists()) return

        val metadata = buildVorbisMetadata(request)
        if (request.optBoolean("embed_lyrics", true)) {
            fetchLyrics(request)?.let { metadata["LYRICS"] = it }
        }
        var coverPath: String? = null
        if (request.optBoolean("embed_max_quality_cover", true)) {
            val coverUrl = request.optString("cover_url", "")
            if (coverUrl.isNotEmpty()) coverPath = downloadCoverToTemp(context.cacheDir, coverUrl)
        }

        try {
            when (extOf(filePath)) {
                "opus", "ogg" -> embedOpus(filePath, metadata, coverPath)
                "m4a" -> embedM4a(filePath, metadata, coverPath)
                "mp3" -> embedMp3(filePath, metadata, coverPath)
            }
            // FFmpeg dictionaries collapse repeated keys. The existing engine
            // editor writes real repeated Vorbis comments and preserves cover/lyrics.
            if (extOf(filePath) in listOf("opus", "ogg") &&
                request.optString("artist_tag_mode").trim().equals("split_vorbis", true)) {
                Engines.current.editFileMetadata(filePath, vorbisArtistFields(request).toString())
            }
        } finally {
            deleteTempCover(coverPath)
        }
    }

    internal fun buildVorbisMetadata(request: JSONObject): MutableMap<String, String> {
        val out = mutableMapOf<String, String>()
        fun put(key: String, value: String?) { if (!value.isNullOrEmpty()) out[key] = value }
        put("TITLE", request.optString("track_name", ""))
        put("ARTIST", tagValue(request, "artist", "artist_name"))
        put("ALBUM", request.optString("album_name", ""))
        put("ALBUMARTIST", tagValue(request, "album_artist", "album_artist"))
        put("DATE", request.optString("release_date", ""))
        put("ISRC", request.optString("isrc", ""))
        put("GENRE", tagValue(request, "genre", "genre"))
        put("ORGANIZATION", request.optString("label", ""))
        put("COPYRIGHT", request.optString("copyright", ""))
        put("COMPOSER", tagValue(request, "composer", "composer"))
        val trackNumber = request.optInt("track_number", 0)
        if (trackNumber > 0) out["TRACKNUMBER"] = trackNumber.toString()
        val discNumber = request.optInt("disc_number", 0)
        if (discNumber > 0) out["DISCNUMBER"] = discNumber.toString()
        for (tag in excludedTags(request)) out.remove(optionalTags.getValue(tag))
        return out
    }

    /** Engine key of each tag the user may leave out, and the Vorbis key written for it. */
    private val optionalTags = mapOf(
        "genre" to "GENRE", "composer" to "COMPOSER", "comment" to "COMMENT",
        "label" to "ORGANIZATION", "copyright" to "COPYRIGHT", "isrc" to "ISRC", "upc" to "BARCODE",
    )

    internal fun excludedTags(request: JSONObject): Set<String> {
        val tags = request.optJSONArray("excluded_download_tags") ?: return emptySet()
        return (0 until tags.length()).map { tags.optString(it) }.filter { it in optionalTags }.toSet()
    }

    private fun separator(request: JSONObject, field: String): String =
        request.optJSONObject("metadata_separators")?.optString(field, "")
            ?.takeIf { it.length <= 16 && it.none { c -> c <= '\u001f' || c == '\u007f' } } ?: ""

    internal fun tagValue(request: JSONObject, field: String, source: String): String {
        var value = request.optString(source, "")
        if (field in listOf("artist", "album_artist") &&
            request.optString("artist_tag_mode").trim().equals("primary", true)) {
            value = PrimaryArtist.of(value)
        }
        val separator = separator(request, field)
        return if (separator.isEmpty()) value else
            value.split(Regex("\\s*[,;]\\s*")).map { it.trim() }
                .filter { it.isNotEmpty() }.joinToString(separator)
    }

    internal fun vorbisArtistFields(request: JSONObject): JSONObject = JSONObject()
        .put("artist_tag_mode", "split_vorbis")
        .put("artist", request.optString("artist_name", ""))
        .put("album_artist", request.optString("album_artist", ""))
        .put("artist_separator", separator(request, "artist"))
        .put("album_artist_separator", separator(request, "album_artist"))

    private fun fetchLyrics(request: JSONObject): String? {
        return try {
            val spotifyId = request.optString("spotify_id", "")
            val lrc = Engines.current.getLyricsLRC(
                spotifyId,
                request.optString("track_name", ""),
                request.optString("artist_name", ""),
                "",
                request.optLong("duration_ms", 0L),
            )
            val trimmed = lrc.trim()
            if (trimmed.isEmpty() || trimmed == "[instrumental:true]") null else trimmed
        } catch (_: Exception) {
            null
        }
    }

    internal fun downloadCoverToTemp(directory: File, url: String): String? {
        var file: File? = null
        var connection: HttpURLConnection? = null
        return try {
            val http = URL(url).openConnection() as HttpURLConnection
            connection = http
            http.connectTimeout = 10_000
            http.readTimeout = 10_000
            http.inputStream.use { input ->
                val ext = if (url.lowercase().contains(".png")) "png" else "jpg"
                val temp = File.createTempFile("cover_", ".$ext", directory)
                file = temp
                val size = temp.outputStream().use { output -> input.copyTo(output) }
                check(size > 0) { "Empty cover response" }
                temp.absolutePath
            }
        } catch (e: Exception) {
            Log.w(TAG, "Cover download failed", e)
            deleteTempCover(file?.absolutePath)
            null
        } finally {
            connection?.disconnect()
        }
    }

    internal fun deleteTempCover(path: String?) {
        if (path == null) return
        try {
            val file = File(path)
            if (file.exists() && !file.delete()) Log.w(TAG, "Temporary cover cleanup failed")
        } catch (e: Exception) {
            Log.w(TAG, "Temporary cover cleanup failed", e)
        }
    }

    private fun appendMetadataArgs(args: MutableList<String>, metadata: Map<String, String>) {
        for ((key, value) in metadata) {
            args.add("-metadata")
            args.add("$key=$value")
        }
    }

    private fun coverPictureBlockBase64(coverPath: String): String? {
        return try {
            val bytes = File(coverPath).readBytes()
            check(bytes.isNotEmpty()) { "Empty cover image" }
            val png = bytes.size >= 4 && bytes[0] == 0x89.toByte() &&
                bytes[1] == 'P'.code.toByte() && bytes[2] == 'N'.code.toByte() &&
                bytes[3] == 'G'.code.toByte()
            val mime = if (png) "image/png" else "image/jpeg"
            val mimeBytes = mime.toByteArray(Charsets.UTF_8)
            val block = java.io.ByteArrayOutputStream()
            fun writeU32(v: Int) {
                block.write((v ushr 24) and 0xFF); block.write((v ushr 16) and 0xFF)
                block.write((v ushr 8) and 0xFF); block.write(v and 0xFF)
            }
            writeU32(3) // picture type: front cover
            writeU32(mimeBytes.size); block.write(mimeBytes)
            writeU32(0) // description length
            writeU32(0); writeU32(0); writeU32(0); writeU32(0) // width, height, depth, colors
            writeU32(bytes.size); block.write(bytes)
            Base64.getEncoder().encodeToString(block.toByteArray())
        } catch (e: Exception) {
            Log.w(TAG, "Could not build cover picture block", e)
            null
        }
    }

    internal fun moveOutput(from: File, to: File, atomic: Boolean) {
        if (atomic) {
            Files.move(from.toPath(), to.toPath(), StandardCopyOption.ATOMIC_MOVE,
                StandardCopyOption.REPLACE_EXISTING)
        } else if (!from.renameTo(to)) {
            // A filesystem rename never unlinks the destination before copying.
            throw IOException("Cannot rename $from to $to")
        }
    }

    internal fun replaceOutput(temp: File, original: File,
                               mover: (File, File, Boolean) -> Unit = ::moveOutput) {
        try {
            mover(temp, original, true)
        } catch (_: IOException) {
            // Some Android sdcardfs mounts reject atomic moves. Try a rename
            // only: copying with overwrite can destroy the original on failure.
            mover(temp, original, false)
        }
    }

    internal fun runAndReplace(args: List<String>, tempOutput: String, originalPath: String,
                               mover: (File, File, Boolean) -> Unit = ::moveOutput,
                               ffmpeg: (List<String>) -> Boolean = {
                                   ReturnCode.isSuccess(FFmpegKit.executeWithArguments(it.toTypedArray()).returnCode)
                               }) {
        val temp = File(tempOutput)
        try {
            if (!ffmpeg(args) || !temp.isFile || temp.length() == 0L) {
                throw IOException("Metadata FFmpeg failed or produced empty output")
            }
        } catch (e: Exception) {
            // Promotion has not begun; the original is known intact.
            temp.delete()
            throw e
        }
        // On promotion failure retain the complete staged output for recovery.
        replaceOutput(temp, File(originalPath), mover)
    }

    private fun embedOpus(opusPath: String, metadata: Map<String, String>, coverPath: String?) {
        val picture = coverPath?.let(::coverPictureBlockBase64) ?: existingOpusPicture(opusPath)
        val tempOutput = File.createTempFile("temp_embed_", ".opus", File(opusPath).absoluteFile.parentFile).absolutePath
        runAndReplace(opusMetadataArgs(opusPath, tempOutput, metadata, picture), tempOutput, opusPath)
    }

    // FFmpeg exposes the Vorbis picture comment as a video stream. The Opus
    // muxer accepts the comment but rejects a mapped video stream.
    internal fun existingOpusPicture(path: String): String? {
        val info = FFprobeKit.getMediaInformation(path).mediaInformation
            ?: throw IOException("Could not probe Opus cover")
        if (info.streams.none { it.type == "video" }) return null
        val cover = File.createTempFile("cover_", ".img", File(path).absoluteFile.parentFile)
        try {
            val args = arrayOf("-v", "error", "-y", "-i", path, "-map", "0:v:0",
                "-c:v", "copy", "-frames:v", "1", "-f", "image2", "-update", "1", cover.path)
            check(ReturnCode.isSuccess(FFmpegKit.executeWithArguments(args).returnCode)) {
                "Could not extract existing Opus cover"
            }
            return coverPictureBlockBase64(cover.path)
                ?: throw IOException("Could not preserve existing Opus cover")
        } finally {
            deleteTempCover(cover.path)
        }
    }

    internal fun opusMetadataArgs(path: String, output: String, metadata: Map<String, String>,
                                  picture: String?): List<String> {
        val args = mutableListOf(
            "-v", "error", "-hide_banner", "-i", path, "-map", "0:a",
            "-map_metadata", "-1", "-map_metadata:s:a", "-1", "-c:a", "copy",
        )
        appendMetadataArgs(args, metadata)
        if (picture != null) appendMetadataArgs(args, mapOf("METADATA_BLOCK_PICTURE" to picture))
        args.add(output); args.add("-y")
        return args
    }

    private fun embedM4a(m4aPath: String, metadata: Map<String, String>, coverPath: String?) {
        val tempOutput = File.createTempFile("temp_embed_", ".m4a", File(m4aPath).absoluteFile.parentFile).absolutePath
        runAndReplace(attachedPictureMetadataArgs(m4aPath, tempOutput, metadata, coverPath, true), tempOutput, m4aPath)
    }

    private fun embedMp3(mp3Path: String, metadata: Map<String, String>, coverPath: String?) {
        val tempOutput = File.createTempFile("temp_embed_", ".mp3", File(mp3Path).absoluteFile.parentFile).absolutePath
        runAndReplace(attachedPictureMetadataArgs(mp3Path, tempOutput, metadata, coverPath, false), tempOutput, mp3Path)
    }

    internal fun attachedPictureMetadataArgs(path: String, output: String, metadata: Map<String, String>,
                                             coverPath: String?, m4a: Boolean): List<String> {
        val args = mutableListOf("-v", "error", "-hide_banner", "-i", path)
        if (coverPath != null) args.addAll(listOf("-i", coverPath))
        args.addAll(listOf("-map", "0:a", "-map", if (coverPath == null) "0:v?" else "1:v",
            "-c:a", "copy", "-c:v", "copy", "-disposition:v", "attached_pic", "-map_metadata", "-1"))
        if (coverPath != null) {
            args.addAll(listOf("-metadata:s:v", "title=Album cover", "-metadata:s:v", "comment=Cover (front)"))
        }
        // The ipod muxer on FFmpeg 8+ drops attached artwork.
        if (m4a) args.addAll(listOf("-f", "mp4")) else args.addAll(listOf("-id3v2_version", "3"))
        appendMetadataArgs(args, if (m4a) convertToM4aTags(metadata) else convertToId3Tags(metadata))
        args.add(output); args.add("-y")
        return args
    }

    private fun convertToM4aTags(metadata: Map<String, String>): Map<String, String> {
        val map = mapOf(
            "TITLE" to "title", "ARTIST" to "artist", "ALBUM" to "album",
            "ALBUMARTIST" to "album_artist", "TRACKNUMBER" to "track", "DISCNUMBER" to "disc",
            "DATE" to "date", "GENRE" to "genre", "ISRC" to "isrc", "COMPOSER" to "composer",
            "COPYRIGHT" to "copyright", "ORGANIZATION" to "organization", "LYRICS" to "lyrics",
        )
        return metadata.mapNotNull { (k, v) -> map[k]?.let { it to v } }.toMap()
    }

    private fun convertToId3Tags(metadata: Map<String, String>): Map<String, String> {
        val map = mapOf(
            "TITLE" to "title", "ARTIST" to "artist", "ALBUM" to "album",
            "ALBUMARTIST" to "album_artist", "TRACKNUMBER" to "track", "DISCNUMBER" to "disc",
            "DATE" to "date", "GENRE" to "genre", "ISRC" to "TSRC", "COMPOSER" to "composer",
            "LYRICS" to "lyrics",
        )
        return metadata.mapNotNull { (k, v) -> map[k]?.let { it to v } }.toMap()
    }
}
