package xyz.losslessmusic.app.importer

import org.json.JSONObject

/** Entry points for the activity and the download service. */
internal object OnlineImports {
    private val hosts = ImportHosts()
    private val player = ImportPlayServer(hosts)
    private val resolver = ImportResolver(hosts, player::urlFor)
    private val downloader = ImportDownloader(hosts)

    fun isImport(requestJson: String): Boolean =
        runCatching { JSONObject(requestJson).optJSONObject("import_source") != null }.getOrDefault(false)

    /** The song list, or `{error_code, error}` for a failure the screen explains. */
    fun resolve(input: String): String = try {
        resolver.resolve(input).toString()
    } catch (e: ImportException) {
        JSONObject().put("error_code", e.code).put("error", e.message).toString()
    }

    fun download(requestJson: String, cancel: ImportCancel, onProgress: (Long, Long) -> Unit): JSONObject =
        downloader.download(JSONObject(requestJson), cancel, onProgress)
}
