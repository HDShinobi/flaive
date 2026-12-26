package xyz.losslessmusic.app.importer

import org.json.JSONObject
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import java.io.File
import java.nio.file.Files
import java.util.concurrent.CopyOnWriteArrayList
import java.util.zip.CRC32

/** Opens archives that other programs encrypted; see the README beside them. */
class ArchiveLockTest {
    private val zipPassword = "mật khẩu"
    private val song = ByteArray(70_001) { (it % 251).toByte() }
    private lateinit var archive: ByteArray
    private var name = "Album.zip"
    private val requests = CopyOnWriteArrayList<String>()
    private lateinit var server: FakeHttpServer
    private lateinit var hosts: ImportHosts
    private lateinit var root: File

    @Before fun setUp() {
        root = Files.createTempDirectory("locked").toFile()
        server = FakeHttpServer { exchange ->
            requests += exchange.headers["Range"]!!
            val (from, to) = Regex("bytes=(\\d+)-(\\d*)").find(exchange.headers["Range"]!!)!!.destructured
            val end = minOf(to.toIntOrNull() ?: Int.MAX_VALUE, archive.size - 1)
            exchange.respond(206, archive.copyOfRange(from.toInt(), end + 1),
                mapOf("Content-Range" to "bytes $from-$end/${archive.size}", "Content-Disposition" to "attachment; filename=\"$name\""))
        }
        hosts = ImportHosts(ImportHttp(5_000), ImportEndpoints(server.url, server.url, server.url, server.url))
    }

    @After fun tearDown() {
        server.stop()
        root.deleteRecursively()
    }

    private fun load(file: String) {
        archive = javaClass.getResourceAsStream("/importer/$file")!!.readBytes()
        name = file
    }

    private fun resolve(password: String?) =
        ImportResolver(hosts) { _, _ -> null }.resolve("https://drive.google.com/file/d/locked-file-1/view", password)
    private fun code(action: () -> Unit) = assertThrows(ImportException::class.java) { action() }.code

    @Test fun `opens every kind of encrypted zip`() {
        for (file in listOf("zip-aes128-store", "zip-aes128-deflate", "zip-aes256-store", "zip-aes256-deflate",
            "zip-legacy-store", "zip-legacy-deflate", "zip-legacy-crc-deflate")) {
            load("$file.zip")
            assertEquals(file, ImportException.LOCKED, code { resolve(null) })
            requests.clear()
            assertEquals(file, ImportException.WRONG_PASSWORD, code { resolve("sai") })
            assertTrue("$file: a wrong password must be cheap to find", requests.size <= 4)

            val source = resolve(zipPassword).getJSONArray("tracks").getJSONObject(0).getJSONObject("import_source")
            // As in the queue, the description passes through text.
            val spec = JSONObject(source.toString()).getJSONObject("file")
            for (offset in listOf(0, 1, 15, 16, 33_333, 65_537, 70_000)) {
                assertArrayEquals("$file from $offset", song.copyOfRange(offset, song.size),
                    hosts.open(spec).open(offset.toLong()).use { it.readBytes() })
            }
            val result = ImportDownloader(hosts, 1).download(
                JSONObject().put("output_dir", "$root/$file").put("import_source", source), ImportCancel()) { _, _ -> }
            assertTrue("$file: $result", result.getBoolean("success"))
            assertArrayEquals(song, File(result.getString("file_path")).readBytes())
        }
    }

    @Test fun `notices a damaged encrypted zip`() {
        load("zip-aes256-store.zip")
        val source = resolve(zipPassword).getJSONArray("tracks").getJSONObject(0).getJSONObject("import_source")
        archive[archive.size / 2]++
        val result = ImportDownloader(hosts, 1).download(
            JSONObject().put("output_dir", root.path).put("import_source", source), ImportCancel()) { _, _ -> }
        assertEquals("import_corrupt", result.getString("error_type"))
    }

    private fun rarEntry(file: String): Pair<ImportFile, ZipEntryInfo> {
        load(file)
        val remote = hosts.remote(JSONObject().put("type", "drive").put("id", "x"))
        val entry = RemoteRar.list(remote, password = "password").single { it.name == "stest2.txt" }
        assertTrue(entry.readable)
        return ImportFile(remote, JSONObject().put("password", "password").put("zip", JSONObject()
            .put("offset", entry.headerOffset).put("compressed", entry.compressedSize).put("size", entry.size)
            .put("method", entry.method).put("crc", entry.crc).put("at_data", true)
            .put("lock", JSONObject(entry.lock!!.toJson().toString())))) to entry
    }

    @Test fun `opens files that WinRAR encrypted, hidden names included`() {
        for (file in listOf("rar5-psw.rar", "rar5-hpsw.rar")) {
            val (content, _) = rarEntry(file)
            val bytes = content.open(0).use { it.readBytes() }
            assertEquals(file, 2048, bytes.size)
            assertTrue(file, content.intact(CRC32().apply { update(bytes) }.value))
            assertFalse(file, content.intact(1))
            for (offset in listOf(1, 16, 1000, 2047)) {
                assertArrayEquals("$file from $offset", bytes.copyOfRange(offset, 2048), content.open(offset.toLong()).use { it.readBytes() })
            }
        }
    }

    @Test fun `asks for the password of a rar and tells a wrong one`() {
        load("rar5-hpsw.rar")
        val remote = hosts.remote(JSONObject().put("type", "drive").put("id", "x"))
        assertEquals(ImportException.LOCKED, code { RemoteRar.list(remote) })
        assertEquals(ImportException.WRONG_PASSWORD, code { RemoteRar.list(remote, password = "sai") })
        load("rar5-psw.rar")
        val lock = RemoteRar.list(hosts.remote(JSONObject().put("type", "drive").put("id", "x"))).first().lock!!
        assertEquals(ImportException.WRONG_PASSWORD, code { lock.unlock("sai", 64) { _, _ -> error("not needed") } })
    }

    @Test fun `refuses a rar that asks for endless work`() {
        val key = Rar5Lock.Key(ByteArray(16), 30, null)
        assertEquals(ImportException.UNSUPPORTED, code { key.secrets("x") })
    }
}
