package xyz.losslessmusic.app.importer

import org.json.JSONArray
import org.json.JSONObject

/** Turns a link or code into the list of songs behind it. */
internal class ImportResolver(private val hosts: ImportHosts, private val playUrl: (JSONObject, String) -> String?) {
    companion object {
        private const val MAX_DEPTH = 5
        private const val MAX_FOLDERS = 100
        private const val MAX_ZIPS = 200
        private const val MAX_SONGS = 4_000
        private val AUDIO = setOf("flac", "mp3", "m4a", "aac", "ogg", "opus", "wav", "aif", "aiff", "ape", "wv", "dsf", "dff")
        private val PLAYABLE = setOf("flac", "mp3", "m4a", "aac", "ogg", "opus", "wav")
        private val IMAGE = setOf("jpg", "jpeg", "png")
        private val ARCHIVE = setOf("zip", "rar")
        private val COVER_NAMES = listOf("folder", "cover", "front", "album")
        fun extensionOf(name: String) = name.substringAfterLast('.', "").lowercase()
    }

    /** A file found behind the link. [path] uses '/' and starts at the album or collection folder. */
    private class Found(val path: String, val spec: JSONObject)

    /** [archives] are named only: reading each one costs requests that count against its download limit. */
    private class Listing(
        val title: String, val files: List<Found>, val skipped: Int, val archives: List<Found> = emptyList())

    /** Counts what could not be listed so a partial result is never shown as complete. */
    private class Limits(var folders: Int = 0, var zips: Int = 0, var skipped: Int = 0) {
        /** Shared by every folder and archive behind one link. */
        var entries = RemoteZip.MAX_ENTRIES

        /** Letters in the names and paths of those entries, which stay in memory. */
        private var letters = 32 * 1024 * 1024L

        fun charge(count: Long) {
            letters -= count
            if (letters < 0) throw ImportException(ImportException.UNSUPPORTED, "This link holds too many files")
        }
    }

    /** [password] opens an archive that the link itself points to. */
    fun resolve(input: String, password: String? = null): JSONObject {
        val link = ImportLink.parse(input)
            ?: throw ImportException(ImportException.UNSUPPORTED, "Not a supported link or code")
        return resolve(if (link is ImportLink.DowncodeCode) decode(link.code) else link, password)
    }

    /** The songs of one entry of `archives` in an earlier answer; [spec] may also hold a `password`. */
    fun openArchive(path: String, spec: JSONObject): JSONObject {
        val inside = unpack(Found(path, spec))
        return describe(Listing(path.substringAfterLast('/').substringBeforeLast('.'), inside.files, inside.skipped), root = false)
    }

    private fun decode(code: String): ImportLink {
        val site = hosts.endpoints.downcode
        // The service answers only requests that come from its own page.
        val answer = JSONObject(hosts.http.postJson("$site/api/decode", JSONObject().put("code", code).toString(),
            mapOf("Origin" to site, "Referer" to "$site/")))
        val target = answer.optString("success")
        if (target.isEmpty()) throw ImportException(ImportException.NOT_FOUND, "This Downcode code does not exist")
        // Follow only the hosts we support, never an arbitrary address from the service.
        return ImportLink.parse(target)?.takeIf { it !is ImportLink.DowncodeCode }
            ?: throw ImportException(ImportException.UNSUPPORTED, "This code points to a site that is not supported")
    }

    private fun resolve(link: ImportLink, password: String?): JSONObject = when (link) {
        is ImportLink.ArchiveLink -> JSONObject().put("forward_url", link.url)
        is ImportLink.TransferLink -> describe(transfer(link.xh, password))
        is ImportLink.DriveFolderLink -> describe(driveFolder(link.id, link.resourceKey, password))
        is ImportLink.DriveFileLink -> describe(try {
            driveFile(link.id, link.resourceKey, password)
        } catch (e: ImportException) {
            if (!link.maybeFolder || e.transient) throw e
            driveFolder(link.id, link.resourceKey, password)
        })
        is ImportLink.DowncodeCode -> error("resolved by the caller")
    }

    // ------------------------------------------------------------ hosts

    private fun driveSpec(id: String, resourceKey: String?) =
        JSONObject().put("type", "drive").put("id", id).apply { resourceKey?.let { put("resource_key", it) } }

    private fun driveFile(id: String, resourceKey: String?, password: String?): Listing {
        val file = DriveFile(hosts.http, hosts.endpoints, id, resourceKey)
        val size = file.requireSize()
        val name = file.name?.ifEmpty { null } ?: "$id.zip"
        return single(name, driveSpec(id, resourceKey).put("size", size).put("password", password), file)
    }

    private fun driveFolder(id: String, resourceKey: String?, password: String?): Listing {
        val limits = Limits()
        val found = ArrayList<Found>()
        val archives = ArrayList<Found>()
        var title = ""
        val seen = HashSet<String>()
        fun visit(folderId: String, key: String?, prefix: String, depth: Int) {
            if (!seen.add(folderId)) return
            if (depth > MAX_DEPTH || limits.folders >= MAX_FOLDERS) {
                limits.skipped++
                return
            }
            limits.folders++
            val folder = hosts.folders.list(folderId, key)
            if (depth == 0) title = folder.title
            for (entry in folder.entries) {
                val path = prefix + segment(entry.name)
                if (entry.isFolder) visit(entry.id, entry.resourceKey, "$path/", depth + 1)
                else add(found, archives, path, driveSpec(entry.id, entry.resourceKey), limits)
            }
        }
        visit(id, resourceKey, "", 0)
        return listing(title, found, archives, limits, password)
    }

    private fun transfer(xh: String, password: String?): Listing {
        val transfer = hosts.transfers.list(xh)
        val byHandle = transfer.nodes.associateBy { it.handle }
        val limits = Limits()
        val found = ArrayList<Found>()
        val archives = ArrayList<Found>()
        for (node in transfer.nodes.filter { !it.isFolder }) {
            val folders = ArrayDeque<String>()
            var parent = byHandle[node.parent]
            // The root folder is the transfer itself.
            while (parent != null && byHandle.containsKey(parent.parent) && folders.size < 32) {
                folders.addFirst(segment(parent.name))
                parent = byHandle[parent.parent]
            }
            val spec = JSONObject().put("type", "transferit").put("xh", xh).put("node", node.handle)
                .put("key", node.key).put("size", node.size)
            add(found, archives, (folders + segment(node.name)).joinToString("/"), spec, limits)
        }
        return listing(transfer.title, found, archives, limits, password)
    }

    /** A lone archive is what the link is about, so it is opened right away. */
    private fun listing(title: String, found: List<Found>, archives: List<Found>, limits: Limits,
                        password: String?): Listing {
        val lone = archives.singleOrNull()?.takeIf { found.none { file -> extensionOf(file.path) in AUDIO } }
            ?: return Listing(title, found, limits.skipped, archives)
        val inside = unpack(Found(lone.path, lone.spec.put("password", password)))
        return Listing(title, found + inside.files, limits.skipped + inside.skipped)
    }

    private fun unpack(archive: Found): Listing {
        val limits = Limits()
        val folder = archive.path.substringBeforeLast('/', "").let { if (it.isEmpty()) "" else "$it/" }
        val inside = archive(archive.path.substringAfterLast('/'), archive.spec, hosts.remote(archive.spec), limits)
        limits.charge(inside.files.size.toLong() * folder.length)
        return Listing(inside.title, inside.files.map { Found(folder + it.path, it.spec) }, inside.skipped)
    }

    private fun single(name: String, spec: JSONObject, file: RemoteFile): Listing = when (extensionOf(name)) {
        in ARCHIVE -> archive(name, spec, file, Limits())
        in AUDIO -> Listing("", listOf(Found(segment(name), spec)), 0)
        else -> throw ImportException(ImportException.UNSUPPORTED, "Only .zip and .rar archives and audio files are supported")
    }

    private fun archive(name: String, spec: JSONObject, file: RemoteFile, limits: Limits): Listing {
        val password = spec.optString("password").ifEmpty { null }
        val all = if (extensionOf(name) == "rar") RemoteRar.list(file, maxEntries = limits.entries, password = password)
            else RemoteZip.list(file, maxEntries = limits.entries)
        limits.entries -= all.size
        limits.charge(all.sumOf { it.name.length.toLong() })
        // Listing it revealed the size, which a Drive folder does not tell.
        val sized = JSONObject(spec.toString()).put("size", file.size).apply { remove("password") }.toString()
        fun describe(entry: ZipEntryInfo) = JSONObject(sized).put("zip", JSONObject()
            .put("offset", entry.headerOffset).put("compressed", entry.compressedSize)
            .put("size", entry.size).put("method", entry.method).put("crc", entry.crc)
            .put("lock", entry.lock?.toJson()).apply { if (entry.atData) put("at_data", true) })
            .apply { if (entry.lock != null) put("password", password) }
        val entries = all.filter { !it.name.endsWith('/') }
        // Tell a wrong password now, not after hundreds of megabytes.
        entries.firstOrNull { it.readable && it.lock != null && extensionOf(it.name) in AUDIO }
            ?.let { ImportFile(file, describe(it)).unlock() }
        val found = ArrayList<Found>()
        var locked = 0
        for (entry in entries) {
            // Windows tools may write backslashes.
            val path = entry.name.replace('\\', '/').split('/')
                .filter { it.isNotBlank() && it != "." && it != ".." }.joinToString("/")
            if (!isMedia(path)) continue
            if (!entry.readable || entry.lock != null && password == null) {
                if (extensionOf(path) in AUDIO) locked++ // a picture is no loss worth reporting
                continue
            }
            found += Found(path, describe(entry))
        }
        if (locked > 0 && found.none { extensionOf(it.path) in AUDIO }) {
            throw ImportException(ImportException.UNSUPPORTED, "This archive is encrypted or its songs are compressed in an unsupported way")
        }
        val title = name.substringBeforeLast('.')
        return Listing(title, rooted(found, title), locked)
    }

    private fun add(found: MutableList<Found>, archives: MutableList<Found>, path: String, spec: JSONObject, limits: Limits) {
        if (isMedia(path)) {
            if (limits.entries <= 0) limits.skipped++
            else {
                limits.entries--
                limits.charge(path.length.toLong())
                found += Found(path, spec)
            }
        } else if (extensionOf(path) in ARCHIVE) {
            if (limits.zips++ >= MAX_ZIPS) {
                limits.skipped++
                return
            }
            archives += Found(path, spec)
        }
    }

    // ------------------------------------------------------------ result

    private fun segment(name: String) = name.replace('/', ' ').trim().ifEmpty { "_" }

    private fun isMedia(path: String): Boolean {
        val name = path.substringAfterLast('/')
        return !name.startsWith("._") && !path.startsWith("__MACOSX/") &&
            (extensionOf(name) in AUDIO || extensionOf(name) in IMAGE)
    }

    /** Puts everything in one folder, keeping the archive's own when it already has one. */
    private fun rooted(files: List<Found>, title: String): List<Found> {
        val tops = files.map { if ('/' in it.path) it.path.substringBefore('/') else "" }.distinct()
        val hasRoot = tops.size == 1 && tops[0].isNotEmpty() && !TrackNames.isDiscFolder(tops[0])
        val top = segment(title).take(255) // repeated in every path
        return if (hasRoot || title.isBlank()) files else files.map { Found("$top/${it.path}", it.spec) }
    }

    private fun describe(listing: Listing, root: Boolean = true): JSONObject {
        val all = (listing.files + listing.archives).let { if (root) rooted(it, listing.title) else it }
        val files = all.take(listing.files.size)
        val archives = all.drop(listing.files.size).sortedWith(compareBy(TrackNames.naturalOrder) { it.path })
        val allSongs = files.filter { extensionOf(it.path) in AUDIO }
            .sortedWith(compareBy(TrackNames.naturalOrder) { it.path })
        val songs = allSongs.take(MAX_SONGS)
        if (songs.isEmpty() && archives.isEmpty()) throw ImportException(ImportException.EMPTY, "No audio files found")
        val images = files.filter { extensionOf(it.path) in IMAGE && contentSize(it.spec) <= ImportPlayServer.MAX_IMAGE }
            .groupBy { it.path.substringBeforeLast('/', "") }
        val covers = HashMap<String, Found?>()
        val tracks = JSONArray()
        val albums = LinkedHashSet<String>()
        for (song in songs) {
            val guess = TrackNames.guess(song.path)
            guess.album?.let(albums::add)
            val extension = extensionOf(song.path)
            val cover = covers.getOrPut(song.path.substringBeforeLast('/', "")) { coverFor(song.path, images) }
            val source = JSONObject().put("path", song.path).put("file", song.spec)
            cover?.let { source.put("cover", it.spec).put("cover_ext", extensionOf(it.path)) }
            tracks.put(JSONObject()
                .put("id", "import-${ImportFile.idOf(song.spec)}")
                .put("name", guess.title).put("artists", guess.artist)
                .put("album_name", guess.album ?: JSONObject.NULL)
                .put("track_number", guess.track ?: JSONObject.NULL)
                .put("disc_number", guess.disc ?: JSONObject.NULL)
                .put("audio_quality", extension.uppercase())
                .put("preview_url", if (extension in PLAYABLE) playUrl(song.spec, extension) else null)
                .put("import_source", source))
        }
        val cover = covers.values.firstOrNull { it != null }
        return JSONObject()
            .put("title", albums.singleOrNull()?.takeIf { archives.isEmpty() } ?: listing.title.ifBlank { null } ?: all.first().path)
            .put("tracks", tracks)
            .put("archives", JSONArray(archives.map {
                JSONObject().put("id", ImportFile.idOf(it.spec)).put("path", it.path).put("file", it.spec)
                    .put("title", it.path.substringAfterLast('/').substringBeforeLast('.'))
            }))
            .put("cover_url", cover?.let { playUrl(it.spec, extensionOf(it.path)) })
            .put("skipped", listing.skipped + allSongs.size - songs.size)
    }

    private fun contentSize(spec: JSONObject) = spec.optJSONObject("zip")?.optLong("size") ?: spec.optLong("size", -1)

    /** The best picture beside the song, or beside the folder of its disc. */
    private fun coverFor(songPath: String, images: Map<String, List<Found>>): Found? {
        val folder = songPath.substringBeforeLast('/', "")
        val parent = folder.substringBeforeLast('/', "").takeIf { TrackNames.isDiscFolder(folder.substringAfterLast('/')) }
        return listOfNotNull(folder, parent).firstNotNullOfOrNull { place ->
            images[place]?.minWithOrNull(compareBy({ image ->
                val name = image.path.substringAfterLast('/').substringBeforeLast('.').lowercase()
                COVER_NAMES.indexOfFirst { name.startsWith(it) }.let { if (it < 0) COVER_NAMES.size else it }
            }, { it.path }))
        }
    }
}
