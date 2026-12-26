package xyz.losslessmusic.app.importer

import java.io.FilterInputStream
import java.io.IOException
import java.io.InputStream
import java.net.HttpURLConnection
import java.net.URL

/** A failure the UI can explain. [code] is stable; [message] is for logs and the queue row. */
internal class ImportException(
    val code: String, message: String, cause: Throwable? = null,
    /** Already retried as often as it makes sense. */
    private val settled: Boolean = false,
) :
    IOException(message, cause) {
    /** Worth another attempt with the same link. */
    val transient: Boolean get() = code == NETWORK && !settled

    companion object {
        const val NETWORK = "network"
        const val NOT_FOUND = "not_found"
        const val PRIVATE = "private"
        const val QUOTA = "quota"
        const val EXPIRED = "expired"
        const val PASSWORD = "password"
        const val UNSUPPORTED = "unsupported"
        const val CORRUPT = "corrupt"
        const val EMPTY = "empty"
        const val STORAGE = "storage"
        /** The archive itself needs a password; [PASSWORD] is about the page that shares it. */
        const val LOCKED = "locked"
        const val WRONG_PASSWORD = "wrong_password"
        const val CANCELLED = "cancelled"
    }
}

/** Service addresses, replaceable by a local server in tests. */
internal data class ImportEndpoints(
    val drive: String = "https://drive.google.com",
    val driveDownload: String = "https://drive.usercontent.google.com",
    val mega: String = "https://bt7.api.mega.co.nz",
    val downcode: String = "https://downcode.org",
)

/** Closes the socket a blocking read is waiting on, so cancelling does not wait for a timeout. */
internal class ImportCancel {
    @Volatile var isCancelled = false
        private set
    private var active: HttpURLConnection? = null

    fun cancel() {
        val connection = synchronized(this) { isCancelled = true; active }
        runCatching { connection?.disconnect() }
    }

    fun check() {
        if (isCancelled) throw ImportException(ImportException.CANCELLED, "Download cancelled")
    }

    internal fun attach(connection: HttpURLConnection) {
        synchronized(this) { active = connection }
        check()
    }
}

/** The bytes from an offset on, plus what the server said about the whole file. */
internal class RangeResponse(val stream: InputStream, val totalSize: Long, val disposition: String?)

internal class ImportHttp(private val timeoutMs: Int = 30_000) {
    companion object {
        /** In place of an offset: the last bytes of the file. */
        const val FROM_END = -1L

        // Drive serves its plain download page only to browser-like clients.
        private const val USER_AGENT = "Mozilla/5.0 (Linux; Android 13) AppleWebKit/537.36 (KHTML, like Gecko) " +
            "Chrome/126.0 Mobile Safari/537.36"
        private const val MAX_REDIRECTS = 5
        private const val MAX_TEXT = 8 * 1024 * 1024
        private val CONTENT_RANGE = Regex("""bytes (\d+)-(\d+)/(\d+)""")
    }

    fun getText(url: String): String = open(url).use { body(it) }

    fun postJson(url: String, json: String, headers: Map<String, String> = emptyMap()): String =
        open(url, headers + ("Content-Type" to "application/json"), body = json).use { body(it) }

    /**
     * Reads from [offset]; the server must confirm exactly that offset. A page
     * or a full 200 body in place of the requested bytes is an error, never data.
     */
    fun getRange(
        url: String, offset: Long, length: Long = -1, headers: Map<String, String> = emptyMap(),
        cancel: ImportCancel? = null, onRefused: (Int, String) -> ImportException? = { _, _ -> null },
    ): RangeResponse {
        val end = if (length > 0) (offset + length - 1).toString() else ""
        val call = open(url, headers + ("Range" to if (offset == FROM_END) "bytes=-$length" else "bytes=$offset-$end"), cancel = cancel, onRefused = onRefused)
        try {
            val range = CONTENT_RANGE.find(call.connection.getHeaderField("Content-Range").orEmpty())
            val start = if (offset != FROM_END) offset
                else range?.groupValues?.get(3)?.toLongOrNull()?.let { maxOf(0, it - length) }
            if (call.status != 206 || range == null || range.groupValues[1].toLongOrNull() != start) {
                val page = if (call.isPage) body(call) else ""
                throw onRefused(call.status, page)
                    ?: ImportException(ImportException.UNSUPPORTED, "The server does not support partial downloads")
            }
            return RangeResponse(
                object : FilterInputStream(call.stream) { override fun close() = call.close() },
                range.groupValues[3].toLong(),
                call.connection.getHeaderField("Content-Disposition"),
            )
        } catch (e: Exception) {
            call.close()
            throw e
        }
    }

    private class Call(val connection: HttpURLConnection, val status: Int) : AutoCloseable {
        val stream: InputStream get() = connection.inputStream
        val isPage get() = connection.contentType.orEmpty().startsWith("text/html")
        // Without disconnect, closing would first drain the rest of a large file.
        override fun close() = connection.disconnect()
    }

    private fun open(
        url: String, headers: Map<String, String> = emptyMap(), body: String? = null, cancel: ImportCancel? = null,
        onRefused: (Int, String) -> ImportException? = { _, _ -> null },
    ): Call {
        var target = URL(url)
        repeat(MAX_REDIRECTS) {
            cancel?.check()
            val connection = target.openConnection() as HttpURLConnection
            try {
                connection.connectTimeout = timeoutMs
                connection.readTimeout = timeoutMs
                connection.instanceFollowRedirects = false
                connection.setRequestProperty("User-Agent", USER_AGENT)
                // Transparent gzip would break byte offsets.
                connection.setRequestProperty("Accept-Encoding", "identity")
                headers.forEach(connection::setRequestProperty)
                cancel?.attach(connection)
                if (body != null) {
                    connection.requestMethod = "POST"
                    connection.doOutput = true
                    connection.outputStream.use { it.write(body.toByteArray()) }
                }
                val status = connection.responseCode
                if (status in 301..308 && status != 304) {
                    val next = URL(target, connection.getHeaderField("Location").orEmpty())
                    connection.disconnect()
                    if (next.host == "accounts.google.com") {
                        throw ImportException(ImportException.PRIVATE, "This Google Drive link is not public")
                    }
                    // Never downgrade to clear text.
                    if (target.protocol == "https" && next.protocol != "https") {
                        throw ImportException(ImportException.UNSUPPORTED, "Refused an insecure redirect")
                    }
                    target = next
                    return@repeat
                }
                if (status >= 400) {
                    val page = runCatching {
                        connection.errorStream?.use { String(it.readAtMost(64 * 1024)) }
                    }.getOrNull().orEmpty()
                    throw onRefused(status, page) ?: forStatus(status)
                }
                return Call(connection, status)
            } catch (e: ImportException) {
                connection.disconnect()
                throw e
            } catch (e: IOException) {
                connection.disconnect()
                cancel?.check()
                throw ImportException(ImportException.NETWORK, "Network error: ${e.message}", e)
            }
        }
        throw ImportException(ImportException.UNSUPPORTED, "Too many redirects")
    }

    // Worded without "429" or "rate limit": the queue would schedule its own retry on those.
    private fun forStatus(status: Int) = when (status) {
        401, 403 -> ImportException(ImportException.PRIVATE, "Access denied by the server (HTTP $status)")
        404, 410 -> ImportException(ImportException.NOT_FOUND, "File not found on the server")
        429, 509 -> ImportException(ImportException.QUOTA, "Download limit reached for this file, try again later")
        in 500..599 -> ImportException(ImportException.NETWORK, "Server error (HTTP $status)")
        else -> ImportException(ImportException.UNSUPPORTED, "Unexpected answer (HTTP $status)")
    }

    private fun body(call: Call): String = try {
        val bytes = call.stream.readAtMost(MAX_TEXT + 1)
        if (bytes.size > MAX_TEXT) throw ImportException(ImportException.UNSUPPORTED, "Answer is too large")
        String(bytes)
    } catch (e: ImportException) {
        throw e
    } catch (e: IOException) {
        throw ImportException(ImportException.NETWORK, "Network error: ${e.message}", e)
    }
}

internal fun InputStream.readAtMost(limit: Int): ByteArray {
    val out = java.io.ByteArrayOutputStream()
    val buffer = ByteArray(16 * 1024)
    while (out.size() < limit) {
        val count = read(buffer, 0, minOf(buffer.size, limit - out.size()))
        if (count < 0) break
        out.write(buffer, 0, count)
    }
    return out.toByteArray()
}

/** Exactly [size] bytes, or a transient failure when the connection ends early. */
internal fun InputStream.readExactly(size: Int): ByteArray = try {
    readAtMost(size).also {
        if (it.size < size) throw ImportException(ImportException.NETWORK, "Connection closed early")
    }
} catch (e: ImportException) {
    throw e
} catch (e: IOException) {
    throw ImportException(ImportException.NETWORK, "Network error: ${e.message}", e)
}
