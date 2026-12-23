package xyz.losslessmusic.app.importer

import java.net.URI

/** What a pasted link or code points to. */
internal sealed interface ImportLink {
    data class DriveFileLink(val id: String, val resourceKey: String?, val maybeFolder: Boolean = false) : ImportLink
    data class DriveFolderLink(val id: String, val resourceKey: String?) : ImportLink
    data class TransferLink(val xh: String) : ImportLink
    data class ArchiveLink(val url: String) : ImportLink
    data class DowncodeCode(val code: String) : ImportLink

    companion object {
        private val URL = Regex("""https?://[^\s"'<>]+""", RegexOption.IGNORE_CASE)
        private val BARE_CODE = Regex("""\d{4}[- ]?\d{4}""")
        private val CODE = Regex("""(?<!\d)(\d{4})-?(\d{4})(?!\d)""")
        private val DRIVE_FOLDER = Regex("""/folders/([\w-]{10,})""")
        private val DRIVE_FILE = Regex("""/file/(?:u/\d+/)?d/([\w-]{10,})""")
        private val DRIVE_ID = Regex("""[\w-]{10,}""")
        private val TRANSFER = Regex("""/t/([\w-]{12})(?:/|$)""")

        /** Accepts a link, a link inside other text, or a Downcode code. Null when nothing fits. */
        fun parse(input: String): ImportLink? {
            val text = input.trim()
            if (BARE_CODE.matches(text)) return code(text)
            val link = URL.find(text)?.value ?: "https://$text".takeIf { ' ' !in text && '/' in text } ?: return null
            val uri = runCatching { URI(link.trimEnd('.', ',', ')', ']')) }.getOrNull() ?: return null
            val host = uri.host?.lowercase()?.removePrefix("www.") ?: return null
            val path = uri.path.orEmpty()
            val query = uri.rawQuery.orEmpty().split('&').associate {
                it.substringBefore('=') to it.substringAfter('=', "")
            }
            return when (host) {
                "drive.google.com", "docs.google.com", "drive.usercontent.google.com" -> {
                    val key = query["resourcekey"]?.takeIf { it.matches(Regex("""[\w-]+""")) }
                    val folder = DRIVE_FOLDER.find(path)?.groupValues?.get(1)
                    val file = DRIVE_FILE.find(path)?.groupValues?.get(1)
                    val id = query["id"]?.takeIf(DRIVE_ID::matches)
                    when {
                        folder != null -> DriveFolderLink(folder, key)
                        file != null -> DriveFileLink(file, key)
                        id != null && path.endsWith("folderview") -> DriveFolderLink(id, key)
                        // "open?id=" says nothing about which of the two it is.
                        id != null -> DriveFileLink(id, key, maybeFolder = path.endsWith("/open"))
                        else -> null
                    }
                }
                "transfer.it" -> TRANSFER.find(path)?.let { TransferLink(it.groupValues[1]) }
                "archive.org" -> ArchiveLink(uri.toString())
                "downcode.org" -> code(path + "?" + uri.rawQuery.orEmpty() + "#" + uri.rawFragment.orEmpty())
                else -> null
            }
        }

        private fun code(text: String): ImportLink? =
            CODE.find(text.replace(' ', '-'))?.let { DowncodeCode("${it.groupValues[1]}-${it.groupValues[2]}") }
    }
}
