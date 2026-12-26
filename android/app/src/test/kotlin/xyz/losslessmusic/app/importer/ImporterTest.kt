package xyz.losslessmusic.app.importer

import org.json.JSONArray
import org.json.JSONObject
import org.junit.After
import org.junit.Assert.*
import org.junit.Before
import org.junit.Test
import java.io.ByteArrayOutputStream
import java.io.File
import java.net.HttpURLConnection
import java.net.URL
import java.nio.ByteBuffer
import java.nio.file.Files
import java.util.Base64
import java.util.concurrent.CopyOnWriteArrayList
import java.util.zip.CRC32
import java.util.zip.ZipEntry
import java.util.zip.ZipOutputStream
import javax.crypto.Cipher
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec
import kotlin.random.Random

/** Every host is played by one local server; transfer.it content is encrypted here the way MEGA does it. */
class ImporterTest {
    private class Hosted(val name: String, val bytes: ByteArray)

    private val driveFiles = HashMap<String, Hosted>()
    private val driveFolders = HashMap<String, String>()
    private val megaFiles = HashMap<String, ByteArray>()
    private var megaInfo: Any = JSONObject().put("t", base64("Gói nhạc".toByteArray()))
    private var megaNodes = JSONArray()
    private val codes = HashMap<String, String>()
    private val requests = CopyOnWriteArrayList<String>()
    @Volatile private var cutAfter = -1
    @Volatile private var ignoreRange = false

    private lateinit var server: FakeHttpServer
    private lateinit var hosts: ImportHosts
    private lateinit var player: ImportPlayServer
    private lateinit var root: File

    @Before fun setUp() {
        root = Files.createTempDirectory("importer").toFile()
        server = FakeHttpServer(::handle)
        val base = server.url
        hosts = ImportHosts(ImportHttp(timeoutMs = 5_000), ImportEndpoints(base, base, base, base))
        player = ImportPlayServer(hosts)
    }

    @After fun tearDown() {
        player.stop()
        server.stop()
        root.deleteRecursively()
    }

    // ------------------------------------------------------------ fake hosts

    private fun handle(exchange: FakeHttpServer.Exchange) {
        val query = exchange.uri.rawQuery.orEmpty().split('&').associate {
            it.substringBefore('=') to it.substringAfter('=', "")
        }
        val path = exchange.uri.path
        requests += "$path ${exchange.headers["Range"].orEmpty()}".trim()
        when {
            path == "/download" -> {
                val file = driveFiles[query["id"]]
                if (query["id"] == "quota-file-01") page(exchange, 200, "<html>Sorry, Quota exceeded</html>")
                else if (file == null) page(exchange, 404, "<html>nothing</html>")
                else serve(exchange, file.bytes, file.name)
            }
            path == "/embeddedfolderview" -> driveFolders[query["id"]]?.let { page(exchange, 200, it) }
                ?: page(exchange, 404, "")
            path == "/api/decode" -> {
                val code = JSONObject(String(exchange.body)).getString("code")
                if (exchange.headers["Origin"] != hosts.endpoints.downcode) page(exchange, 403, "")
                else page(exchange, 200, JSONObject().put("success", codes[code]).toString())
            }
            path == "/cs" -> {
                val command = JSONArray(String(exchange.body)).getJSONObject(0)
                val answer: Any = when (command.getString("a")) {
                    "xi" -> megaInfo
                    "f" -> JSONObject().put("f", megaNodes)
                    else -> JSONObject().put("g", "${hosts.endpoints.mega}/dl/${command.getString("n")}")
                }
                page(exchange, 200, JSONArray().put(answer).toString())
            }
            path.startsWith("/dl/") -> serve(exchange, megaFiles.getValue(path.removePrefix("/dl/")), null)
        }
    }

    private fun page(exchange: FakeHttpServer.Exchange, status: Int, text: String) =
        exchange.respond(status, text.toByteArray(), mapOf("Content-Type" to "text/html; charset=utf-8"))

    private fun serve(exchange: FakeHttpServer.Exchange, bytes: ByteArray, name: String?) {
        val disposition = name?.let {
            mapOf("Content-Disposition" to "attachment; filename=\"x\"; filename*=UTF-8''" +
                java.net.URLEncoder.encode(it, "UTF-8").replace("+", "%20"))
        }.orEmpty()
        val range = Regex("bytes=(\\d+)-(\\d*)").find(exchange.headers["Range"].orEmpty())
        val ending = Regex("bytes=-(\\d+)").find(exchange.headers["Range"].orEmpty())?.groupValues?.get(1)?.toInt()
        if (range == null && ending == null || ignoreRange) return exchange.respond(200, bytes, disposition)
        val start = ending?.let { maxOf(0, bytes.size - it) } ?: range!!.groupValues[1].toInt()
        val end = if (ending != null) bytes.size - 1 else minOf(range!!.groupValues[2].toIntOrNull() ?: Int.MAX_VALUE, bytes.size - 1)
        val part = bytes.copyOfRange(start, end + 1)
        val cut = cutAfter.takeIf { it in 0 until part.size }
        if (cut != null) cutAfter = -1
        exchange.respond(206, part, disposition + ("Content-Range" to "bytes $start-$end/${bytes.size}"), cut)
    }

    private fun base64(bytes: ByteArray) = Base64.getUrlEncoder().withoutPadding().encodeToString(bytes)

    private fun aes(key: ByteArray) =
        SecretKeySpec(if (key.size == 16) key else ByteArray(16) { (key[it].toInt() xor key[it + 16].toInt()).toByte() }, "AES")

    private fun node(handle: String, parent: String, name: String, key: ByteArray, content: ByteArray?): JSONObject {
        val text = "MEGA${JSONObject().put("n", name)}".toByteArray()
        val attributes = Cipher.getInstance("AES/CBC/NoPadding").run {
            init(Cipher.ENCRYPT_MODE, aes(key), IvParameterSpec(ByteArray(16)))
            doFinal(text.copyOf((text.size + 15) / 16 * 16))
        }
        if (content != null) {
            megaFiles[handle] = Cipher.getInstance("AES/CTR/NoPadding").run {
                init(Cipher.ENCRYPT_MODE, aes(key),
                    IvParameterSpec(ByteBuffer.allocate(16).put(key, 16, 8).putLong(0).array()))
                doFinal(content)
            }
        }
        return JSONObject().put("h", handle).put("p", parent).put("t", if (content == null) 1 else 0)
            .put("a", base64(attributes)).put("k", base64(key)).put("s", content?.size ?: 0)
    }

    /** Headers only: enough for the dimensions, padded to [size]. */
    private fun jpeg(width: Int, height: Int, size: Int) = ByteBuffer.allocate(size)
        .putShort(0xFFD8.toShort()).putShort(0xFFE0.toShort()).putShort(4).putShort(0)
        .putShort(0xFFC0.toShort()).putShort(17).put(8).putShort(height.toShort()).putShort(width.toShort()).array()

    private fun png(width: Int, height: Int) = ByteBuffer.allocate(100)
        .putLong(-0x76afb1b8f2f5e5f6L).putInt(13).putInt(0x49484452).putInt(width).putInt(height).array()

    private fun song(size: Int, seed: Int = 1) = Random(seed).nextBytes(size)

    private fun zip(vararg entries: Triple<String, ByteArray, Boolean>): ByteArray {
        val out = ByteArrayOutputStream()
        ZipOutputStream(out).use { zip ->
            for ((name, bytes, stored) in entries) {
                zip.putNextEntry(ZipEntry(name).apply {
                    if (stored) {
                        method = ZipEntry.STORED
                        size = bytes.size.toLong()
                        crc = CRC32().apply { update(bytes) }.value
                    }
                })
                zip.write(bytes)
                zip.closeEntry()
            }
        }
        return out.toByteArray()
    }

    private fun resolve(input: String) = ImportResolver(hosts, player::urlFor).resolve(input)
    private fun tracks(result: JSONObject) = result.getJSONArray("tracks").let { a -> List(a.length()) { a.getJSONObject(it) } }
    private fun archives(result: JSONObject) = result.getJSONArray("archives").let { a -> List(a.length()) { a.getJSONObject(it) } }
    private fun open(archive: JSONObject) = ImportResolver(hosts, player::urlFor)
        .openArchive(archive.getString("path"), archive.getJSONObject("file"))
    private fun failure(input: String) = assertThrows(ImportException::class.java) { resolve(input) }.code

    private fun download(track: JSONObject, cancel: ImportCancel = ImportCancel(), cover: Boolean = false,
                         progress: (Long, Long) -> Unit = { _, _ -> }): JSONObject =
        ImportDownloader(hosts, retryDelayMs = 1).download(JSONObject().put("output_dir", root.path)
            .put("save_folder_cover", cover).put("import_source", track.getJSONObject("import_source")), cancel, progress)

    private fun play(url: String, range: String? = null, method: String = "GET") =
        (URL(url).openConnection() as HttpURLConnection).apply {
            requestMethod = method
            range?.let { setRequestProperty("Range", it) }
        }

    private fun driveLink(id: String) = "https://drive.google.com/file/d/$id/view?usp=sharing"

    // ------------------------------------------------------------ links

    @Test fun `recognises supported links and codes`() {
        val id = "0B7EVK8r0v71pZjFTYXZWM3FlRnM"
        assertEquals(ImportLink.DriveFileLink(id, null), ImportLink.parse(driveLink(id)))
        assertEquals(ImportLink.DriveFileLink(id, "0-ab_C"),
            ImportLink.parse("Album đây: https://drive.google.com/uc?export=download&id=$id&resourcekey=0-ab_C nhé"))
        assertEquals(ImportLink.DriveFileLink(id, null, maybeFolder = true),
            ImportLink.parse("https://drive.google.com/open?id=$id"))
        assertEquals(ImportLink.DriveFolderLink(id, null), ImportLink.parse("https://drive.google.com/drive/u/0/folders/$id"))
        assertEquals(ImportLink.TransferLink("dFc9CDghxLaS"), ImportLink.parse("transfer.it/t/dFc9CDghxLaS"))
        assertEquals(ImportLink.DowncodeCode("1234-5678"), ImportLink.parse(" 12345678 "))
        assertEquals(ImportLink.DowncodeCode("1234-5678"), ImportLink.parse("https://downcode.org/?code=1234-5678"))
        assertEquals(ImportLink.ArchiveLink("https://archive.org/details/tape"),
            ImportLink.parse("https://archive.org/details/tape"))
        for (bad in listOf("", "miles davis", "https://drive.google.com.evil.example/file/d/$id/view",
            "https://example.com/t/dFc9CDghxLaS", "https://transfer.it/t/short", "123456789")) {
            assertNull(bad, ImportLink.parse(bad))
        }
    }

    @Test fun `guesses song details from the path`() {
        assertEquals(GuessedTrack("Tone A", "", "Test Album", 1, 2), TrackNames.guess("Test Album/CD2/01 - Tone A.flac"))
        assertEquals(GuessedTrack("Song - Live", "Artist", "Album", 3, null), TrackNames.guess("Artist - Album/03. Song - Live.mp3"))
        assertEquals(GuessedTrack("Hello", "Adele", "Hits", 1, null), TrackNames.guess("VA - Hits/01 Adele - Hello.mp3"))
        assertEquals(GuessedTrack("Song", "", "2001 - Album", 5, 1), TrackNames.guess("2001 - Album/1-05 Song.flac"))
        assertEquals(GuessedTrack("99 Luftballons", "Nena", null, null, null), TrackNames.guess("Nena - 99 Luftballons.flac"))
        assertEquals(listOf("2 b", "10 a"), listOf("10 a", "2 b").sortedWith(TrackNames.naturalOrder))
    }

    @Test fun `file names stay inside the folder and within length limits`() {
        assertEquals("_", TrackNames.safeName(".."))
        assertEquals("a b.flac", TrackNames.safeName("a/b.flac"))
        assertEquals("AC DC.mp3", TrackNames.safeName("AC:DC?.mp3"))
        val long = TrackNames.safeName("ễ".repeat(300) + ".flac")
        assertTrue(long.endsWith(".flac") && long.toByteArray().size <= 200)
    }

    // ------------------------------------------------------------ archives

    @Test fun `lists plays and downloads songs of a zip on Drive without fetching it whole`() {
        val stored = song(2_000_000)
        val packed = ByteArray(300_000) { (it / 1000).toByte() }
        val filler = song(3_000_000, seed = 9)
        driveFiles["zip-file-0001"] = Hosted("Gói 1.zip", zip(
            Triple("Album X/", ByteArray(0), true),
            Triple("Album X/cover.jpg", jpeg(600, 600, 5_000), true),
            Triple("Album X/CD1/10 - Mười.flac", stored, true),
            Triple("Album X/CD1/02 - Hai.flac", packed, false),
            Triple("Album X/booklet.pdf", filler, true),
            Triple("__MACOSX/Album X/CD1/._02 - Hai.flac", ByteArray(10), true)))

        val result = resolve(driveLink("zip-file-0001"))
        assertEquals("Album X", result.getString("title"))
        val songs = tracks(result)
        assertEquals(listOf("Hai", "Mười"), songs.map { it.getString("name") })
        assertEquals(listOf(1, 1), songs.map { it.getInt("disc_number") })
        assertEquals(2, songs.map { it.getString("id") }.toSet().size)
        assertTrue("listing must read only the end of the archive", requests.all { it.contains("bytes=") } && requests.size <= 3)

        // Playing: any offset, stored and compressed alike.
        for ((track, content) in songs.zip(listOf(packed, stored))) {
            val url = track.getString("preview_url")
            assertArrayEquals(content, play(url).inputStream.readBytes())
            val part = play(url, "bytes=100001-100500")
            assertEquals(206, part.responseCode)
            assertEquals("bytes 100001-100500/${content.size}", part.getHeaderField("Content-Range"))
            assertArrayEquals(content.copyOfRange(100_001, 100_501), part.inputStream.readBytes())
            assertEquals(416, play(url, "bytes=99999999-").responseCode)
            val head = play(url, method = "HEAD")
            assertEquals(200, head.responseCode)
            assertEquals(content.size.toLong(), head.contentLengthLong)
        }
        assertEquals("image/jpeg", play(result.getString("cover_url")).contentType)
        assertEquals(404, play(songs[0].getString("preview_url").replace(Regex("/[0-9a-f]{32}/"), "/wrong/")).responseCode)

        // Downloading: same bytes, folders kept, cover saved, a repeat is recognised.
        val seen = ArrayList<Long>()
        val first = download(songs[0], cover = true) { done, total -> seen += done; assertEquals(packed.size.toLong(), total) }
        assertTrue(first.toString(), first.getBoolean("success"))
        val file = File(root, "Album X/CD1/02 - Hai.flac")
        assertEquals(file.path, first.getString("file_path"))
        assertArrayEquals(packed, file.readBytes())
        assertEquals(packed.size.toLong(), seen.last())
        assertEquals(5_000L, File(root, "Album X/CD1/folder.jpg").length())
        assertTrue(download(songs[0]).getBoolean("already_exists"))
        assertArrayEquals(stored, File(download(songs[1]).getString("file_path")).readBytes())
        assertEquals(emptyList<File>(), root.walk().filter { it.name.endsWith(".part") }.toList())
    }

    @Test fun `keeps a different file that already has the name`() {
        driveFiles["song-file-001"] = Hosted("Bài.flac", song(1000))
        File(root, "Bài.flac").writeText("mine")
        val result = download(tracks(resolve(driveLink("song-file-001"))).single())
        assertEquals("Bài (2).flac", File(result.getString("file_path")).name)
        assertEquals("mine", File(root, "Bài.flac").readText())
    }

    @Test fun `skips a numbered file with the same size but different bytes`() {
        val bytes = song(1000)
        driveFiles["song-file-001"] = Hosted("Bài.flac", bytes)
        File(root, "Bài.flac").writeText("mine")
        File(root, "Bài (2).flac").writeBytes(song(1000, 2))
        val result = download(tracks(resolve(driveLink("song-file-001"))).single())
        assertEquals(File(root, "Bài (3).flac"), File(result.getString("file_path")))
        assertFalse(result.getBoolean("already_exists"))
        assertArrayEquals(bytes, File(root, "Bài (3).flac").readBytes())
        assertEquals("mine", File(root, "Bài.flac").readText())
        assertArrayEquals(song(1000, 2), File(root, "Bài (2).flac").readBytes())
    }

    @Test fun `reports an identical numbered file as already existing`() {
        val bytes = song(1000)
        driveFiles["song-file-001"] = Hosted("Bài.flac", bytes)
        File(root, "Bài.flac").writeText("mine")
        val existing = File(root, "Bài (2).flac")
        existing.writeBytes(bytes)
        val result = download(tracks(resolve(driveLink("song-file-001"))).single())
        assertEquals(existing, File(result.getString("file_path")))
        assertTrue(result.getBoolean("already_exists"))
        assertEquals(setOf("Bài.flac", existing.name), root.list()!!.toSet())
    }

    @Test fun `reads 64-bit indexes, leading data and legacy names`() {
        val bytes = song(500)
        val plain = zip(Triple("A/01 x.mp3", bytes, true))
        // Rewrite the end of the archive the way tools do for more than 4 GB.
        val end = plain.size - 22
        val index = ByteBuffer.wrap(plain).order(java.nio.ByteOrder.LITTLE_ENDIAN)
        val directorySize = index.getInt(end + 12).toLong()
        val directoryOffset = index.getInt(end + 16).toLong()
        val big = ByteBuffer.allocate(end + 56 + 20 + 22).order(java.nio.ByteOrder.LITTLE_ENDIAN).put(plain, 0, end)
            .putInt(0x06064b50).putLong(44).putShort(45).putShort(45).putInt(0).putInt(0)
            .putLong(1).putLong(1).putLong(directorySize).putLong(directoryOffset)
            .putInt(0x07064b50).putInt(0).putLong(end.toLong()).putInt(1)
            .putInt(0x06054b50).putInt(0).putShort(-1).putShort(-1).putInt(-1).putInt(-1).putShort(0).array()
        driveFiles["zip64-file-01"] = Hosted("big.zip", big)
        driveFiles["prefix-zip-01"] = Hosted("sfx.zip", song(777, 5) + plain)
        for (id in listOf("zip64-file-01", "prefix-zip-01")) {
            val result = download(tracks(resolve(driveLink(id))).single())
            assertArrayEquals(id, bytes, File(result.getString("file_path")).readBytes())
        }

        // "Café.mp3" in the DOS code page, without the UTF-8 flag.
        val legacy = zip(Triple("Caf~.mp3", bytes, true)).map { if (it == '~'.code.toByte()) 0x82.toByte() else it }.toByteArray()
        for (at in 0 until legacy.size - 4) {
            val signature = ByteBuffer.wrap(legacy, at, 4).order(java.nio.ByteOrder.LITTLE_ENDIAN).int
            if (signature == 0x04034b50) legacy[at + 7] = 0
            if (signature == 0x02014b50) legacy[at + 9] = 0
        }
        driveFiles["legacy-zip-01"] = Hosted("old.zip", legacy)
        assertEquals("Café", tracks(resolve(driveLink("legacy-zip-01"))).single().getString("name"))
    }

    @Test fun `limits the number of entries and the size of pictures`() {
        val many = ByteArrayOutputStream()
        ZipOutputStream(many).use { zip -> repeat(50_001) { zip.putNextEntry(ZipEntry("$it.mp3")); zip.closeEntry() } }
        driveFiles["many-files-01"] = Hosted("many.zip", many.toByteArray())
        assertEquals(ImportException.UNSUPPORTED, failure(driveLink("many-files-01")))

        driveFiles["huge-image-01"] = Hosted("cover.jpg", ByteArray(ImportPlayServer.MAX_IMAGE.toInt() + 1))
        val image = JSONObject().put("type", "drive").put("id", "huge-image-01")
        assertEquals(413, play(player.urlFor(image, "jpg")).responseCode)

        // Small files with huge dimensions, and files that are no picture at all.
        for ((id, bytes, status) in listOf(
            Triple("good-image-01", jpeg(3000, 3000, 900), 200), Triple("wide-image-01", jpeg(60_000, 60_000, 900), 413),
            Triple("good-png-0001", png(1000, 1000), 200), Triple("wide-png-0001", png(50_000, 50_000), 413),
            Triple("not-image-001", song(900), 415))) {
            driveFiles[id] = Hosted("x", bytes)
            assertEquals(id, status, play(player.urlFor(JSONObject().put("type", "drive").put("id", id), "jpg")).responseCode)
        }
    }

    @Test fun `pictures that hide their real size are refused`() {
        fun frame(side: Int) = ByteBuffer.allocate(19).putShort(0xFFC0.toShort()).putShort(17).put(8)
            .putShort(side.toShort()).putShort(side.toShort()).array()
        // Read as a segment, the marker's "length" would jump over the large frame.
        fun hidden(marker: Int) = ByteBuffer.allocate(100).putShort(0xFFD8.toShort())
            .putShort((0xFF00 or marker).toShort()).putShort(21).put(frame(60_000)).put(frame(100)).array()
        for (marker in listOf(0x00, 0x01, 0xD0, 0xD7, 0xD8, 0xD9, 0xDA)) {
            assertEquals("marker $marker", null, ImageSize.pixels(hidden(marker)))
        }
        assertEquals(10_000L, ImageSize.pixels(hidden(0xE0))) // a real segment is skipped by decoders too
        assertEquals(1_000_000L, ImageSize.pixels(png(1000, 1000)))
        assertEquals(null, ImageSize.pixels(png(1000, 1000).also { it[12] = 't'.code.toByte() }))
        assertEquals(null, ImageSize.pixels(png(1000, 1000).also { it[11] = 14 }))
    }

    @Test fun `long names from the host cannot be multiplied without end`() {
        fun entry(id: String, name: String) = """<div class="flip-entry" id="entry-$id"><a href="https://drive.google.com/file/d/$id/view"><div class="flip-entry-title">$name</div></a></div>"""
        fun folder(id: String, name: String) = """<div class="flip-entry" id="entry-$id"><a href="https://drive.google.com/drive/folders/$id"><div class="flip-entry-title">$name</div></a></div>"""
        fun page(title: String, body: String) = "<title>$title</title><div class=\"flip-entries\">$body</div>"
        driveFolders["long-title-01"] = page("T".repeat(500_000), entry("song-one-001", "a.mp3") + entry("song-two-001", "b.mp3"))
        val path = tracks(resolve("https://drive.google.com/drive/folders/long-title-01"))[0].getJSONObject("import_source").getString("path")
        assertEquals("T".repeat(255) + "/a.mp3", path)

        // 200 songs below a folder name of 200,000 letters would need 40 million.
        driveFolders["long-outer-01"] = page("N", folder("long-inner-01", "F".repeat(200_000)))
        driveFolders["long-inner-01"] = page("F", (100..299).joinToString("") { entry("song-many-$it", "$it.mp3") })
        assertEquals(ImportException.UNSUPPORTED, assertThrows(ImportException::class.java) {
            resolve("https://drive.google.com/drive/folders/long-outer-01")
        }.code)
    }

    @Test fun `a heavy archive does not affect the others behind the link`() {
        val half = ByteArrayOutputStream()
        ZipOutputStream(half).use { zip -> repeat(30_000) { zip.putNextEntry(ZipEntry("$it.txt")); zip.closeEntry() } }
        fun entry(id: String) = """<div class="flip-entry" id="entry-$id"><a href="https://drive.google.com/file/d/$id/view"><div class="flip-entry-title">$id.zip</div></a></div>"""
        driveFolders["heavy-folder1"] = "<title>N</title><div class=\"flip-entries\">" +
            listOf("small-zip-001", "heavy-zip-001", "heavy-zip-002").joinToString("") { entry(it) } + "</div>"
        driveFiles["small-zip-001"] = Hosted("s.zip", zip(Triple("a.mp3", song(10), true)))
        driveFiles["heavy-zip-001"] = Hosted("1.zip", half.toByteArray())
        driveFiles["heavy-zip-002"] = Hosted("2.zip", half.toByteArray())
        val result = resolve("https://drive.google.com/drive/folders/heavy-folder1")
        assertEquals(listOf("heavy-zip-001", "heavy-zip-002", "small-zip-001"), archives(result).map { it.getString("title") })
        assertThrows(ImportException::class.java) { open(archives(result)[0]) }
        assertEquals(1, tracks(open(archives(result)[2])).size)
    }

    @Test fun `hostile entry names cannot leave the download folder`() {
        driveFiles["evil-file-001"] = Hosted("evil.zip", zip(
            Triple("../../outside.mp3", song(10), true), Triple("/abs/..\\..\\x.mp3", song(11), true)))
        for (track in tracks(resolve(driveLink("evil-file-001")))) {
            val path = File(download(track).getString("file_path")).canonicalFile
            assertTrue(path.path, path.startsWith(root.canonicalFile))
        }
        val forged = JSONObject().put("import_source", JSONObject().put("path", "../../../etc/x.mp3").put("file",
            JSONObject().put("type", "drive").put("id", "evil-file-001")))
        val path = File(download(forged).getString("file_path")).canonicalFile
        assertTrue(path.path, path.startsWith(root.canonicalFile))
    }

    @Test fun `damaged content is reported and not kept`() {
        val bytes = song(4000)
        val archive = zip(Triple("A/x.flac", bytes, true))
        archive[1000] = (archive[1000] + 1).toByte()
        driveFiles["damaged-zip-1"] = Hosted("a.zip", archive)
        val result = download(tracks(resolve(driveLink("damaged-zip-1"))).single())
        assertFalse(result.getBoolean("success"))
        assertEquals("import_corrupt", result.getString("error_type"))
        assertEquals(0, root.walk().count { it.isFile })
        driveFiles["truncated-zip"] = Hosted("a.zip", archive.copyOf(3000))
        assertEquals(ImportException.CORRUPT, failure(driveLink("truncated-zip")))
    }

    // ------------------------------------------------------------ hosts

    @Test fun `lists nested public Drive folders with their archives`() {
        fun entry(id: String, name: String, folder: Boolean) =
            """<div class="flip-entry" id="entry-$id"><div><a href="https://drive.google.com/${if (folder) "drive/folders/$id" else "file/d/$id/view"}"><div class="flip-entry-title">$name</div></a></div></div>"""
        fun folder(title: String, vararg entries: String) =
            "<html><head><title>$title</title></head><div class=\"flip-entries\">${entries.joinToString("")}</div></html>"
        driveFolders["root-folder-1"] = folder("Nhạc &amp; Phim", entry("sub-folder-01", "Ca sĩ - Đĩa đầu", true),
            entry("packed-file-1", "Khác.zip", false), entry("broken-file-1", "Hỏng.zip", false),
            entry("readme-file-1", "readme.txt", false))
        driveFolders["sub-folder-01"] = folder("Đĩa", entry("loose-file-01", "01 Một.mp3", false),
            entry("root-folder-1", "Vòng lặp", true))
        driveFiles["loose-file-01"] = Hosted("01 Một.mp3", song(3000))
        driveFiles["packed-file-1"] = Hosted("Khác.zip", zip(Triple("a.mp3", song(100), true)))
        driveFiles["broken-file-1"] = Hosted("Hỏng.zip", song(300))

        val result = resolve("https://drive.google.com/drive/folders/root-folder-1")
        assertEquals("Nhạc & Phim", result.getString("title"))
        assertEquals(0, result.getInt("skipped"))
        assertTrue("archives are listed without reading them", requests.none { it.startsWith("/download") })
        val (broken, packed) = archives(result)
        assertEquals(listOf("Hỏng", "Khác"), listOf(broken, packed).map { it.getString("title") })
        assertEquals(ImportException.CORRUPT, assertThrows(ImportException::class.java) { open(broken) }.code)
        requests.clear()
        val inside = open(packed)
        assertEquals("Khác", inside.getString("title"))
        assertEquals("the end of the archive says it all", 1, requests.size)
        val songs = tracks(result) + tracks(inside)
        assertEquals(listOf("Nhạc & Phim/Ca sĩ - Đĩa đầu/01 Một.mp3", "Nhạc & Phim/Khác/a.mp3"),
            songs.map { it.getJSONObject("import_source").getString("path") })
        assertEquals("Ca sĩ", songs[0].getString("artists"))
        // The folder page gives no size; the download still reports and checks one.
        assertEquals(3000L, File(download(songs[0]).getString("file_path")).length())
        assertEquals("Nhạc & Phim", resolve("https://drive.google.com/open?id=root-folder-1").getString("title"))
    }

    @Test fun `explains why a Drive file is not available`() {
        assertEquals(ImportException.QUOTA, failure(driveLink("quota-file-01")))
        assertEquals(ImportException.NOT_FOUND, failure(driveLink("missing-file-1")))
        driveFiles["text-file-001"] = Hosted("notes.txt", song(10))
        assertEquals(ImportException.UNSUPPORTED, failure(driveLink("text-file-001")))
        driveFiles["no-range-0001"] = Hosted("a.mp3", song(10))
        ignoreRange = true
        assertEquals(ImportException.UNSUPPORTED, failure(driveLink("no-range-0001")))
    }

    @Test fun `decrypts transfer it songs at any offset, zipped or not`() {
        val loose = song(200_003, 4)
        val zipped = song(70_001, 6)
        val archive = zip(Triple("Trong zip/01 Kín.flac", zipped, true))
        megaNodes = JSONArray()
            .put(node("ROOT", "", "Gói nhạc", song(16, 10), null))
            .put(node("DIR1", "ROOT", "Đĩa hát", song(16, 11), null))
            .put(node("FILE1", "DIR1", "02 Bài.flac", song(32, 12), loose))
            .put(node("FILE2", "ROOT", "kho.zip", song(32, 13), archive))
        val listed = resolve("https://transfer.it/t/dFc9CDghxLaS")
        val songs = tracks(open(archives(listed).single())) + tracks(listed)
        assertEquals(listOf("Gói nhạc/Trong zip/01 Kín.flac", "Gói nhạc/Đĩa hát/02 Bài.flac"),
            songs.map { it.getJSONObject("import_source").getString("path") })
        for ((track, content) in songs.zip(listOf(zipped, loose))) {
            assertArrayEquals(content, File(download(track).getString("file_path")).readBytes())
            assertArrayEquals(content.copyOfRange(33_333, 40_000),
                play(track.getString("preview_url"), "bytes=33333-39999").inputStream.readBytes())
        }
        megaInfo = -8
        assertEquals(ImportException.EXPIRED, failure("https://transfer.it/t/dFc9CDghxLaS"))
        megaInfo = JSONObject().put("pw", 1)
        assertEquals(ImportException.PASSWORD, failure("https://transfer.it/t/dFc9CDghxLaS"))
    }

    @Test fun `a Downcode code leads only to supported hosts`() {
        driveFiles["coded-file-01"] = Hosted("Bài.mp3", song(10))
        codes["1111-2222"] = driveLink("coded-file-01")
        codes["3333-4444"] = "https://archive.org/details/tape"
        codes["5555-6666"] = "http://192.168.1.1/admin"
        assertEquals("Bài", tracks(resolve("1111-2222")).single().getString("name"))
        assertEquals("https://archive.org/details/tape", resolve("33334444").getString("forward_url"))
        assertEquals(ImportException.UNSUPPORTED, failure("5555-6666"))
        assertEquals(ImportException.NOT_FOUND, failure("9999-9999"))
    }

    // ------------------------------------------------------------ interruptions

    @Test fun `continues after a dropped connection`() {
        val bytes = song(900_000)
        driveFiles["flaky-file-01"] = Hosted("Bài.flac", bytes)
        val track = tracks(resolve(driveLink("flaky-file-01"))).single()
        cutAfter = 300_000
        val result = download(track)
        assertTrue(result.toString(), result.getBoolean("success"))
        assertArrayEquals(bytes, File(result.getString("file_path")).readBytes())
        val resumed = requests.last().substringAfter("bytes=").substringBefore('-').toInt()
        assertTrue("resumed at $resumed", resumed in 1..300_000)
    }

    @Test fun `cancelling stops the download and removes the partial file`() {
        driveFiles["long-file-001"] = Hosted("Bài.flac", song(3_000_000))
        val cancel = ImportCancel()
        val result = download(tracks(resolve(driveLink("long-file-001"))).single(), cancel) { done, _ ->
            if (done > 0) cancel.cancel()
        }
        assertFalse(result.getBoolean("success"))
        assertEquals("cancelled", result.getString("error_type"))
        assertEquals(0, root.walk().count { it.isFile })
    }
}
