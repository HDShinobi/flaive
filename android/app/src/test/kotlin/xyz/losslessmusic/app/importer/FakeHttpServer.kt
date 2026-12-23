package xyz.losslessmusic.app.importer

import java.io.BufferedInputStream
import java.io.InputStream
import java.io.OutputStream
import java.net.InetAddress
import java.net.ServerSocket
import java.net.Socket
import java.net.URI
import java.util.TreeMap
import java.util.concurrent.Executors

/** Minimal HTTP/1.1 server for tests: one request per connection. */
internal class FakeHttpServer(private val handler: (Exchange) -> Unit) {
    class Exchange(val method: String, val uri: URI, val headers: Map<String, String>, val body: ByteArray,
                   private val out: OutputStream) {
        /** [cut] closes the connection after that many body bytes. */
        fun respond(status: Int, bytes: ByteArray, headers: Map<String, String> = emptyMap(), cut: Int? = null) {
            val head = "HTTP/1.1 $status X\r\nContent-Length: ${bytes.size}\r\nConnection: close\r\n" +
                headers.entries.joinToString("") { "${it.key}: ${it.value}\r\n" } + "\r\n"
            out.write(head.toByteArray())
            out.write(bytes, 0, cut ?: bytes.size)
            out.flush()
        }
    }

    private val socket = ServerSocket(0, 50, InetAddress.getByName("127.0.0.1"))
    private val pool = Executors.newCachedThreadPool()
    val url = "http://127.0.0.1:${socket.localPort}"

    init {
        pool.execute {
            while (!socket.isClosed) {
                val client = runCatching { socket.accept() }.getOrNull() ?: break
                pool.execute { client.use { runCatching { serve(it) } } }
            }
        }
    }

    fun stop() {
        socket.close()
        pool.shutdownNow()
    }

    private fun serve(client: Socket) {
        val input = BufferedInputStream(client.getInputStream())
        val (method, target) = line(input).split(' ')
        val headers = TreeMap<String, String>(String.CASE_INSENSITIVE_ORDER)
        while (true) {
            val header = line(input).ifEmpty { break }
            headers[header.substringBefore(':')] = header.substringAfter(':').trim()
        }
        val body = input.readExactly(headers["Content-Length"]?.toInt() ?: 0)
        handler(Exchange(method, URI(target), headers, body, client.getOutputStream()))
    }

    private fun line(input: InputStream): String {
        val text = StringBuilder()
        while (true) {
            val next = input.read()
            if (next < 0 || next == '\n'.code) return text.toString().trimEnd('\r')
            text.append(next.toChar())
        }
    }
}
