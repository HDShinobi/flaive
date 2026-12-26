package xyz.losslessmusic.app.importer

import org.json.JSONObject
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.file.Files
import java.util.concurrent.Callable
import java.util.concurrent.CopyOnWriteArrayList
import java.util.concurrent.Executors
import java.util.zip.CRC32
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import kotlin.random.Random

/** An album in one archive must cost one download, whatever the number of songs. */
class ImportArchivesTest {
    private val songs = List(12) { Random(it).nextBytes(200_000) }
    private var archive = ByteArrayOutputStream().also { out ->
        ZipOutputStream(out).use { zip ->
            songs.forEachIndexed { index, bytes ->
                zip.putNextEntry(ZipEntry("Album/%02d - Song.flac".format(index + 1)).apply {
                    method = ZipEntry.STORED
                    size = bytes.size.toLong()
                    crc = CRC32().apply { update(bytes) }.value
                })
                zip.write(bytes)
            }
        }
    }.toByteArray()
    private val requests = CopyOnWriteArrayList<String>()
    @Volatile private var refuse = false
    @Volatile private var cutAfter = -1
    private lateinit var server: FakeHttpServer
    private lateinit var hosts: ImportHosts
    private lateinit var root: File
    private lateinit var kept: File

    @Before fun setUp() {
        root = Files.createTempDirectory("archives").toFile()
        kept = File(root, "kept")
        server = FakeHttpServer { exchange ->
            requests += exchange.headers["Range"].orEmpty()
            if (refuse) return@FakeHttpServer exchange.respond(200, "<html>Quota exceeded</html>".toByteArray(),
                mapOf("Content-Type" to "text/html"))
            val (from, to) = Regex("bytes=(\\d+)-(\\d*)").find(exchange.headers["Range"]!!)!!.destructured
            val end = minOf(to.toIntOrNull() ?: Int.MAX_VALUE, archive.size - 1)
            val part = archive.copyOfRange(from.toInt(), end + 1)
            val cut = cutAfter.takeIf { it in 0 until part.size }?.also { cutAfter = -1 }
            exchange.respond(206, part, mapOf("Content-Range" to "bytes $from-$end/${archive.size}",
                "Content-Disposition" to "attachment; filename=\"Album.zip\""), cut)
        }
        hosts = ImportHosts(ImportHttp(5_000), ImportEndpoints(server.url, server.url, server.url, server.url))
    }

    @After fun tearDown() {
        server.stop()
        root.deleteRecursively()
    }

    private fun sources(password: String? = null): List<JSONObject> {
        val found = ImportResolver(hosts) { _, _ -> null }
            .resolve("https://drive.google.com/file/d/album-file-01/view", password)
        requests.clear()
        return found.getJSONArray("tracks").let { list -> List(list.length()) { list.getJSONObject(it).getJSONObject("import_source") } }
    }

    private fun archives(free: Long = Long.MAX_VALUE) = ImportArchives(hosts, kept, retryDelayMs = 1) { free }

    private fun download(archives: ImportArchives, source: JSONObject, cancel: ImportCancel = ImportCancel(),
                         progress: (Long, Long) -> Unit = { _, _ -> }) =
        ImportDownloader(hosts, 1, archives).download(JSONObject().put("output_dir", File(root, "out").path)
            .put("import_source", source), cancel, progress)

    private fun assertSaved(results: List<JSONObject>) = results.forEachIndexed { index, result ->
        assertTrue(result.toString(), result.getBoolean("success"))
        assertArrayEquals(songs[index], File(result.getString("file_path")).readBytes())
    }

    @Test fun `an album is one request, even with songs downloading side by side`() {
        val sources = sources()
        val archives = archives().apply { plan(sources) }
        val pool = Executors.newFixedThreadPool(3)
        val results = pool.invokeAll(sources.map { Callable { download(archives, it) } }).map { it.get() }
        pool.shutdown()
        assertSaved(results)
        assertEquals(listOf("bytes=0-"), requests)
        assertEquals("the archive goes once its songs are out", 0, kept.listFiles()!!.size)
    }

    @Test fun `an encrypted album is fetched once, and kept when a password turns out wrong`() {
        val song = ByteArray(70_001) { (it % 251).toByte() }
        for (kind in listOf("aes256-store", "aes256-deflate", "legacy-store", "legacy-crc-deflate")) {
            archive = javaClass.getResourceAsStream("/importer/zip-$kind.zip")!!.readBytes()
            val source = sources("mật khẩu").single()
            val again = List(3) { source } // the archive holds one song; three make it worth fetching whole
            fun saveAll(archives: ImportArchives) = again.mapIndexed { index, one ->
                ImportDownloader(hosts, 1, archives).download(JSONObject()
                    .put("output_dir", "$root/$kind-$index").put("import_source", one), ImportCancel()) { _, _ -> }
            }
            val wrong = JSONObject(source.toString()).apply { getJSONObject("file").put("password", "sai") }
            val archives = archives().apply { plan(again + wrong) }
            assertEquals(kind, "import_wrong_password", download(archives, wrong).getString("error_type"))
            assertEquals("$kind: a new password needs no new download", 1, kept.listFiles()!!.size)
            saveAll(archives)

            for (result in saveAll(archives().apply { plan(again) })) {
                assertTrue("$kind: $result", result.getBoolean("success"))
                assertArrayEquals(kind, song, File(result.getString("file_path")).readBytes())
            }
            assertEquals(kind, listOf("bytes=0-"), requests)
            assertEquals(kind, 0, kept.listFiles()!!.size)
        }
    }

    @Test fun `one or two songs are fetched alone`() {
        val few = sources().take(2)
        val archives = archives().apply { plan(few) }
        assertSaved(few.map { download(archives, it) })
        assertFalse(requests.contains("bytes=0-"))
        assertFalse(kept.exists())
    }

    @Test fun `a dropped connection resumes, also in a later run`() {
        val sources = sources()
        cutAfter = 500_000
        assertSaved(archives().run { plan(sources); sources.map { download(this, it) } })
        assertEquals(2, requests.size)
        assertTrue(requests[1], requests[1].substringAfter('=').substringBefore('-').toInt() in 1..500_000)

        File(root, "out").deleteRecursively()
        requests.clear()
        val cancel = ImportCancel()
        val stopped = archives().run {
            plan(sources)
            download(this, sources[0], cancel) { done, _ -> if (done > 0) cancel.cancel() }
        }
        assertEquals("cancelled", stopped.getString("error_type"))
        assertSaved(archives().run { plan(sources); sources.map { download(this, it) } })
        assertEquals(2, requests.size)
        assertNotEquals("bytes=0-", requests[1])
    }

    @Test fun `a refused album is not asked for again by each song`() {
        val sources = sources()
        refuse = true
        val archives = archives().apply { plan(sources) }
        val results = sources.map { download(archives, it) }
        assertEquals(setOf("import_quota"), results.map { it.getString("error_type") }.toSet())
        assertTrue("${requests.size} requests", requests.size <= 5)
    }

    @Test fun `too little space is reported before anything is fetched`() {
        val sources = sources()
        val archives = archives(free = 50L * 1024 * 1024).apply { plan(sources) }
        assertEquals("import_storage", download(archives, sources[0]).getString("error_type"))
        assertEquals(0, requests.size)
    }

    @Test fun `made-up sizes cannot slip past the space check`() {
        val sources = sources()
        sources.forEach { it.getJSONObject("file").getJSONObject("zip").put("size", Long.MAX_VALUE / 2) }
        val archives = archives(free = 1L shl 40).apply { plan(sources) }
        assertEquals("import_storage", download(archives, sources[0]).getString("error_type"))
        assertEquals(0, requests.size)
    }

    @Test fun `an archive replaced on the host is not mixed with the old one`() {
        val sources = sources()
        archive += ByteArray(10)
        val archives = archives().apply { plan(sources) }
        assertEquals("import_corrupt", download(archives, sources[0]).getString("error_type"))
    }

    @Test fun `old leftovers are removed and recent ones kept`() {
        kept.mkdirs()
        val old = File(kept, "old.part").apply { writeText("x"); setLastModified(System.currentTimeMillis() - 25 * 3_600_000L) }
        val recent = File(kept, "recent.part").apply { writeText("x") }
        archives().removeStale()
        assertFalse(old.exists())
        assertTrue(recent.exists())
    }
}
