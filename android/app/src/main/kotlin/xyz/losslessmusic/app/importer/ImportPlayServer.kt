package xyz.losslessmusic.app.importer

import io.ktor.http.ContentType
import io.ktor.http.HttpHeaders
import io.ktor.http.HttpStatusCode
import io.ktor.server.application.install
import io.ktor.server.cio.CIO
import io.ktor.server.engine.EmbeddedServer
import io.ktor.server.engine.EngineConnectorBuilder
import io.ktor.server.engine.embeddedServer
import io.ktor.server.plugins.autohead.AutoHeadResponse
import io.ktor.server.response.header
import io.ktor.server.response.respond
import io.ktor.server.response.respondBytes
import io.ktor.server.response.respondOutputStream
import io.ktor.server.routing.RoutingContext
import io.ktor.server.routing.get
import io.ktor.server.routing.routing
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.io.IOException
import java.security.SecureRandom

/**
 * Gives the audio player a plain address for songs that need unpacking or
 * decrypting. Reachable from this phone only, under an unguessable path.
 */
internal class ImportPlayServer(private val hosts: ImportHosts) {
    companion object {
        /** Pictures are decoded in memory, so larger ones are not served. */
        const val MAX_IMAGE = 10L * 1024 * 1024
        private const val MAX_PIXELS = 40_000_000L
        private const val MAX_FILES = 5_000
        private val RANGE = Regex("""bytes=(\d+)-(\d*)""")
    }

    private class Entry(val file: ImportFile, val type: ContentType)

    private val secret = ByteArray(16).also(SecureRandom()::nextBytes).joinToString("") { "%02x".format(it) }
    private val files = object : LinkedHashMap<String, Entry>() {
        override fun removeEldestEntry(eldest: Map.Entry<String, Entry>) = size > MAX_FILES
    }
    private var engine: EmbeddedServer<*, *>? = null
    private var port = 0

    @Synchronized fun urlFor(spec: JSONObject, extension: String): String {
        if (engine == null) start()
        val id = ImportFile.idOf(spec)
        val file = hosts.open(spec)
        // The same song may come back with a corrected password.
        if (files[id]?.file?.password != file.password) files.remove(id)
        files.getOrPut(id) { Entry(file, contentType(extension)) }
        return "http://127.0.0.1:$port/$secret/$id.$extension"
    }

    @Synchronized fun stop() {
        engine?.stop(gracePeriodMillis = 0, timeoutMillis = 500)
        engine = null
    }

    private fun start() {
        val server = embeddedServer(CIO, configure = {
            connectors.add(EngineConnectorBuilder().apply { host = "127.0.0.1"; port = 0 })
        }) {
            install(AutoHeadResponse)
            routing { get("/$secret/{name}") { serve(call.parameters["name"].orEmpty()) } }
        }
        server.start(wait = false)
        port = runBlocking { server.engine.resolvedConnectors().first().port }
        engine = server
    }

    private suspend fun RoutingContext.serve(name: String) {
        val entry = synchronized(this@ImportPlayServer) { files[name.substringBefore('.')] }
            ?: return call.respond(HttpStatusCode.NotFound)
        val size = try {
            withContext(Dispatchers.IO) { entry.file.size() }
        } catch (_: IOException) {
            return call.respond(HttpStatusCode.BadGateway)
        }
        if (entry.type.contentType == "image") return servePicture(entry, size)
        val range = call.request.headers[HttpHeaders.Range]?.let(RANGE::matchEntire)
        val start = range?.groupValues?.get(1)?.toLongOrNull() ?: 0
        val end = minOf(range?.groupValues?.get(2)?.toLongOrNull() ?: Long.MAX_VALUE, size - 1)
        call.response.header(HttpHeaders.AcceptRanges, "bytes")
        if (range != null && (start >= size || end < start)) {
            call.response.header(HttpHeaders.ContentRange, "bytes */$size")
            return call.respond(HttpStatusCode.RequestedRangeNotSatisfiable)
        }
        if (range != null) call.response.header(HttpHeaders.ContentRange, "bytes $start-$end/$size")
        val input = try {
            // A HEAD request needs the headers only.
            if (call.request.local.method.value == "HEAD") ByteArray(0).inputStream()
            else withContext(Dispatchers.IO) { entry.file.open(start) }
        } catch (_: IOException) {
            return call.respond(HttpStatusCode.BadGateway)
        }
        val status = if (range != null) HttpStatusCode.PartialContent else HttpStatusCode.OK
        call.respondOutputStream(entry.type, status, contentLength = end - start + 1) {
            withContext(Dispatchers.IO) {
                input.use { source ->
                    val buffer = ByteArray(64 * 1024)
                    var left = end - start + 1
                    while (left > 0) {
                        val count = source.read(buffer, 0, minOf(buffer.size.toLong(), left).toInt())
                        if (count < 0) throw IOException("Source ended early")
                        write(buffer, 0, count)
                        left -= count
                    }
                }
            }
        }
    }

    /** A small file can still unpack to gigabytes, so the dimensions are checked too. */
    private suspend fun RoutingContext.servePicture(entry: Entry, size: Long) {
        // The size of a picture in a Drive folder is known only now.
        if (size > MAX_IMAGE) return call.respond(HttpStatusCode.PayloadTooLarge)
        val bytes = try {
            withContext(Dispatchers.IO) { entry.file.open(0).use { it.readExactly(size.toInt()) } }
        } catch (_: IOException) {
            return call.respond(HttpStatusCode.BadGateway)
        }
        val pixels = ImageSize.pixels(bytes) ?: return call.respond(HttpStatusCode.UnsupportedMediaType)
        if (pixels > MAX_PIXELS) return call.respond(HttpStatusCode.PayloadTooLarge)
        call.respondBytes(bytes, entry.type)
    }

    private fun contentType(extension: String): ContentType = ContentType.parse(when (extension) {
        "flac" -> "audio/flac"
        "mp3" -> "audio/mpeg"
        "m4a" -> "audio/mp4"
        "aac" -> "audio/aac"
        "ogg", "opus" -> "audio/ogg"
        "wav" -> "audio/wav"
        "jpg", "jpeg" -> "image/jpeg"
        "png" -> "image/png"
        else -> "application/octet-stream"
    })
}
