package xyz.losslessmusic.app

import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.net.InetAddress
import java.net.ServerSocket
import java.util.concurrent.atomic.AtomicInteger
import kotlin.concurrent.thread

class FolderCoverWriterTest {
    @get:Rule val temp = TemporaryFolder()

    @Test fun savesPngByContentTypeWithoutOverwritingExistingCovers() {
        val album = temp.newFolder("album")
        val song = File(album, "song.flac").apply { writeText("audio") }
        val requests = AtomicInteger()
        val artwork = byteArrayOf(0x89.toByte(), 0x50, 0x4e, 0x47)
        val server = ServerSocket(0, 1, InetAddress.getByName("127.0.0.1"))
        val serving = thread(isDaemon = true) {
            try {
                while (!server.isClosed) {
                    server.accept().use { socket ->
                        requests.incrementAndGet()
                        socket.soTimeout = 2000
                        val headers = socket.getInputStream().bufferedReader()
                        while (!headers.readLine().isNullOrEmpty()) { /* drain request */ }
                        socket.getOutputStream().apply {
                            write(("HTTP/1.1 200 OK\r\nContent-Type: image/png\r\n" +
                                "Content-Length: ${artwork.size}\r\nConnection: close\r\n\r\n").toByteArray())
                            write(artwork)
                            flush()
                        }
                    }
                }
            } catch (e: java.net.SocketException) {
                if (!server.isClosed) throw e
            }
        }
        try {
            val request = JSONObject()
                .put("output_dir", album.path)
                .put("cover_url", "http://127.0.0.1:${server.localPort}/art.jpg")
            FolderCoverWriter.maybeWrite(song.path, request)
            assertEquals(0, requests.get())

            request.put("save_folder_cover", true)
            val otherSong = temp.newFile("other.flac")
            FolderCoverWriter.maybeWrite(otherSong.path, request)
            assertEquals(0, requests.get())

            for (name in listOf("folder.jpg", "folder.png", "cover.jpg")) {
                val existing = File(album, name).apply { writeText("user cover") }
                FolderCoverWriter.maybeWrite(song.path, request)
                assertEquals("user cover", existing.readText())
                assertTrue(existing.delete())
            }
            assertEquals(0, requests.get())
            FolderCoverWriter.maybeWrite(song.path, request)
            assertArrayEquals(artwork, File(album, "folder.png").readBytes())
            assertEquals(setOf("song.flac", "folder.png"), album.list()!!.toSet())
        } finally {
            server.close()
            serving.join(2000)
        }
    }
}
