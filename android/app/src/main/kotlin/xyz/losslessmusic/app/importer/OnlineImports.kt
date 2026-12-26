package xyz.losslessmusic.app.importer

import org.json.JSONObject
import java.io.File

/** Entry points for the activity and the download service. */
internal object OnlineImports {
    private val hosts = ImportHosts()
    private val player = ImportPlayServer(hosts)
    private val resolver = ImportResolver(hosts, player::urlFor)
    @Volatile private var archives: ImportArchives? = null

    /** [filesDir] keeps archives between download and unpacking; the system may empty a cache folder meanwhile. */
    @Synchronized fun init(filesDir: File) {
        if (archives == null) archives = ImportArchives(hosts, File(filesDir, "import-archives")).also { it.removeStale() }
    }

    /** Call before a run with all of its requests, so songs of one archive share a single download. */
    fun plan(requestJsons: List<String>) {
        archives?.plan(requestJsons.mapNotNull { runCatching { JSONObject(it).optJSONObject("import_source") }.getOrNull() })
    }

    fun isImport(requestJson: String): Boolean =
        runCatching { JSONObject(requestJson).optJSONObject("import_source") != null }.getOrDefault(false)

    /** The song list, or `{error_code, error}` for a failure the screen explains. */
    fun resolve(input: String, password: String?): String = answer { resolver.resolve(input, password) }

    /** Like [resolve], for one of the `archives` it listed. */
    fun openArchive(path: String, fileJson: String): String = answer { resolver.openArchive(path, JSONObject(fileJson)) }

    private fun answer(action: () -> JSONObject): String = try {
        action().toString()
    } catch (e: ImportException) {
        JSONObject().put("error_code", e.code).put("error", e.message).toString()
    }

    fun download(requestJson: String, cancel: ImportCancel, onProgress: (Long, Long) -> Unit): JSONObject =
        ImportDownloader(hosts, archives = archives).download(JSONObject(requestJson), cancel, onProgress)
}
