package xyz.losslessmusic.app.importer

import org.json.JSONArray
import org.json.JSONObject
import org.json.JSONTokener
import java.io.InputStream
import java.net.URLDecoder
import java.nio.ByteBuffer
import java.util.Base64
import java.util.concurrent.atomic.AtomicLong
import javax.crypto.Cipher
import javax.crypto.CipherInputStream
import javax.crypto.spec.IvParameterSpec
import javax.crypto.spec.SecretKeySpec

/** A file on a file host that can be read from any byte offset. */
internal interface RemoteFile {
    /** Known after the first [open] when the listing did not include it. */
    val size: Long
    fun open(offset: Long, length: Long = -1, cancel: ImportCancel? = null): InputStream

    /** The last [length] bytes, or all of a smaller file; null when the host needs the size first. */
    fun openEnd(length: Int, cancel: ImportCancel? = null): InputStream? = null
}

/** The size of a file whose listing did not include it, learned by reading one byte. */
internal fun RemoteFile.requireSize(cancel: ImportCancel? = null): Long {
    if (size < 0) open(0, 1, cancel).close()
    return size
}

// ---------------------------------------------------------------- Google Drive

internal class DriveFile(
    private val http: ImportHttp, private val endpoints: ImportEndpoints,
    private val id: String, private val resourceKey: String?, knownSize: Long = -1,
) : RemoteFile {
    @Volatile override var size = knownSize
        private set
    @Volatile var name: String? = null
        private set

    override fun open(offset: Long, length: Long, cancel: ImportCancel?) = read(offset, length, cancel)
    override fun openEnd(length: Int, cancel: ImportCancel?) = read(ImportHttp.FROM_END, length.toLong(), cancel)

    private fun read(offset: Long, length: Long, cancel: ImportCancel?): InputStream {
        val key = resourceKey?.let { "&resourcekey=$it" }.orEmpty()
        val url = "${endpoints.driveDownload}/download?id=$id&export=download&confirm=t$key"
        val headers = resourceKey?.let { mapOf("X-Goog-Drive-Resource-Keys" to "$id/$it") }.orEmpty()
        val answer = request(url, offset, length, headers, cancel)
        size = answer.totalSize
        name = name ?: fileName(answer.disposition)
        return answer.stream
    }

    // Near its limit a popular file is refused at random, so one refusal is not final.
    private fun request(url: String, offset: Long, length: Long, headers: Map<String, String>, cancel: ImportCancel?): RangeResponse {
        repeat(QUOTA_RETRIES) {
            try {
                return http.getRange(url, offset, length, headers, cancel, ::refused)
            } catch (e: ImportException) {
                if (e.code != ImportException.QUOTA) throw e
                Thread.sleep(QUOTA_DELAY_MS)
            }
        }
        return http.getRange(url, offset, length, headers, cancel, ::refused)
    }

    // Drive explains most refusals on an HTML page, sometimes with status 200.
    private fun refused(status: Int, page: String): ImportException? = when {
        page.contains("Quota exceeded", ignoreCase = true) ||
            page.contains("download quota", ignoreCase = true) || page.contains("too many users", ignoreCase = true) ->
            ImportException(ImportException.QUOTA, "Google Drive download limit reached for this file, try again later")
        status == 416 -> ImportException(ImportException.EMPTY, "The file is empty")
        status == 404 || status == 500 -> ImportException(ImportException.NOT_FOUND, "File not found on Google Drive")
        status == 401 || status == 403 -> ImportException(ImportException.PRIVATE, "This Google Drive link is not public")
        page.isNotEmpty() -> ImportException(ImportException.UNSUPPORTED, "Google Drive did not return the file")
        else -> null
    }

    companion object {
        private const val QUOTA_RETRIES = 4
        private const val QUOTA_DELAY_MS = 300L

        internal fun fileName(disposition: String?): String? {
            val header = disposition ?: return null
            Regex("""filename\*=UTF-8''([^;]+)""", RegexOption.IGNORE_CASE).find(header)?.let {
                // URLDecoder would turn a literal plus into a space.
                return URLDecoder.decode(it.groupValues[1].replace("+", "%2B"), "UTF-8")
            }
            // Header text arrives as Latin-1.
            return Regex("""filename="([^"]+)"""").find(header)?.groupValues?.get(1)
                ?.let { String(it.toByteArray(Charsets.ISO_8859_1), Charsets.UTF_8) }
        }
    }
}

internal data class DriveEntry(val id: String, val name: String, val isFolder: Boolean, val resourceKey: String?)
internal data class DriveFolder(val title: String, val entries: List<DriveEntry>)

internal class DriveFolders(private val http: ImportHttp, private val endpoints: ImportEndpoints) {
    private companion object {
        val TITLE = Regex("""<title>(.*?)</title>""", RegexOption.DOT_MATCHES_ALL)
        val ENTRY = Regex(
            """id="entry-([\w-]+)".*?<a href="([^"]*)".*?<div class="flip-entry-title">(.*?)</div>""",
            RegexOption.DOT_MATCHES_ALL)
        val RESOURCE_KEY = Regex("""resourcekey=([\w-]+)""")
    }

    fun list(id: String, resourceKey: String?): DriveFolder {
        val key = resourceKey?.let { "&resourcekey=$it" }.orEmpty()
        val page = http.getText("${endpoints.drive}/embeddedfolderview?id=$id$key")
        // An unknown page layout must not look like an empty folder.
        if (!page.contains("flip-entries") && !page.contains("flip-entry")) {
            throw ImportException(ImportException.UNSUPPORTED, "Google Drive did not return the folder list")
        }
        return DriveFolder(
            unescape(TITLE.find(page)?.groupValues?.get(1).orEmpty()).trim(),
            ENTRY.findAll(page).map { match ->
                val (entryId, rawLink, name) = match.destructured
                val link = unescape(rawLink)
                DriveEntry(entryId, unescape(name), "/folders/" in link, RESOURCE_KEY.find(link)?.groupValues?.get(1))
            }.toList(),
        )
    }

    private fun unescape(text: String): String =
        Regex("""&(#x?[0-9a-fA-F]+|\w+);""").replace(text) { match ->
            val name = match.groupValues[1]
            when {
                name.startsWith("#x") -> name.drop(2).toIntOrNull(16)?.let { String(Character.toChars(it)) }
                name.startsWith("#") -> name.drop(1).toIntOrNull()?.let { String(Character.toChars(it)) }
                else -> mapOf("amp" to "&", "lt" to "<", "gt" to ">", "quot" to "\"", "apos" to "'", "nbsp" to " ")[name]
            } ?: match.value
        }
}

// ---------------------------------------------------------------- transfer.it

internal data class TransferNode(
    val handle: String, val parent: String, val isFolder: Boolean, val name: String, val key: String, val size: Long)
internal data class Transfer(val title: String, val nodes: List<TransferNode>)

/** transfer.it runs on MEGA's API: the listing carries each file's key, the content is AES-CTR. */
internal class TransferApi(private val http: ImportHttp, private val endpoints: ImportEndpoints) {
    private val sequence = AtomicLong(System.currentTimeMillis() % 1_000_000_000)

    fun list(xh: String): Transfer {
        // Asked without the access scope, so a password-protected transfer still answers.
        val info = call(JSONObject().put("a", "xi").put("xh", xh), scope = null) as? JSONObject
            ?: throw ImportException(ImportException.UNSUPPORTED, "Unexpected answer from transfer.it")
        if (info.optInt("pw", 0) != 0) throw passwordError()
        val listing = call(JSONObject().put("a", "f").put("c", 1).put("r", 1), xh) as? JSONObject
        val files = listing?.optJSONArray("f")
            ?: throw ImportException(ImportException.UNSUPPORTED, "Unexpected answer from transfer.it")
        val nodes = (0 until files.length()).mapNotNull { index ->
            val node = files.optJSONObject(index) ?: return@mapNotNull null
            val key = node.optString("k")
            TransferNode(node.optString("h"), node.optString("p"), node.optInt("t") != 0,
                MegaCrypto.name(key, node.optString("a")) ?: return@mapNotNull null, key, node.optLong("s", -1))
        }
        val title = runCatching { String(MegaCrypto.decode(info.optString("t"))) }.getOrDefault("")
        return Transfer(title, nodes)
    }

    fun downloadUrl(xh: String, handle: String): String {
        val answer = call(JSONObject().put("a", "g").put("n", handle).put("g", 1).put("ssl", 1), xh) as? JSONObject
        return answer?.optString("g").orEmpty().ifEmpty {
            throw ImportException(ImportException.UNSUPPORTED, "transfer.it did not return a download link")
        }
    }

    private fun call(command: JSONObject, scope: String?): Any {
        for (attempt in 0..3) {
            val access = scope?.let { "&x=$it" }.orEmpty()
            val text = http.postJson("${endpoints.mega}/cs?id=${sequence.incrementAndGet()}$access",
                JSONArray().put(command).toString())
            val parsed = runCatching { JSONTokener(text).nextValue() }.getOrNull()
            val value = if (parsed is JSONArray && parsed.length() > 0) parsed.get(0) else parsed
            when (val code = (value as? Number)?.toInt()) {
                null -> return value ?: break
                -3 -> Thread.sleep(500L shl attempt) // busy, asks to be called again
                -8 -> throw ImportException(ImportException.EXPIRED, "This transfer.it link has expired")
                -9 -> throw ImportException(ImportException.NOT_FOUND, "Transfer not found")
                -14 -> throw passwordError()
                -17, -24 -> throw ImportException(ImportException.QUOTA, "transfer.it download limit reached, try again later")
                else -> throw ImportException(ImportException.UNSUPPORTED, "transfer.it refused the request ($code)")
            }
        }
        throw ImportException(ImportException.NETWORK, "transfer.it is busy")
    }

    private fun passwordError() =
        ImportException(ImportException.PASSWORD, "Password-protected transfers are not supported")
}

internal class TransferFile(
    private val http: ImportHttp, private val api: TransferApi,
    private val xh: String, private val handle: String, private val key: String, override val size: Long,
) : RemoteFile {
    // Download links are temporary: fetched on first use, replaced once refused.
    @Volatile private var url: String? = null

    override fun open(offset: Long, length: Long, cancel: ImportCancel?): InputStream {
        val cached = url
        if (cached != null) {
            try {
                return read(cached, offset, length, cancel)
            } catch (e: ImportException) {
                if (e.code == ImportException.CANCELLED || e.code == ImportException.QUOTA) throw e
            }
        }
        return read(api.downloadUrl(xh, handle).also { url = it }, offset, length, cancel)
    }

    private fun read(url: String, offset: Long, length: Long, cancel: ImportCancel?): InputStream {
        // The cipher can only start on a 16-byte block.
        val skip = (offset % 16).toInt()
        val answer = http.getRange(url, offset - skip, if (length > 0) length + skip else -1, cancel = cancel)
        try {
            val plain = CipherInputStream(answer.stream, MegaCrypto.contentCipher(key, offset - skip))
            plain.readExactly(skip)
            return plain
        } catch (e: Exception) {
            answer.stream.close()
            throw e
        }
    }
}

internal object MegaCrypto {
    fun decode(text: String): ByteArray = Base64.getUrlDecoder().decode(text.trimEnd('='))

    /** File keys hold the AES key folded with the nonce and MAC; folder keys are the AES key itself. */
    private fun aesKey(key: ByteArray): SecretKeySpec = when (key.size) {
        16 -> SecretKeySpec(key, "AES")
        32 -> SecretKeySpec(ByteArray(16) { (key[it].toInt() xor key[it + 16].toInt()).toByte() }, "AES")
        else -> throw ImportException(ImportException.UNSUPPORTED, "Unexpected transfer.it key")
    }

    /** Null when the key does not open the attributes. */
    fun name(key: String, attributes: String): String? = try {
        val cipher = Cipher.getInstance("AES/CBC/NoPadding")
        cipher.init(Cipher.DECRYPT_MODE, aesKey(decode(key)), IvParameterSpec(ByteArray(16)))
        val text = String(cipher.doFinal(decode(attributes))).trimEnd('\u0000')
        if (text.startsWith("MEGA{")) JSONObject(text.drop(4)).optString("n").ifEmpty { null } else null
    } catch (_: Exception) {
        null
    }

    fun contentCipher(key: String, blockOffset: Long): Cipher {
        val bytes = decode(key)
        if (bytes.size != 32) throw ImportException(ImportException.UNSUPPORTED, "Unexpected transfer.it key")
        val counter = ByteBuffer.allocate(16).put(bytes, 16, 8).putLong(blockOffset / 16).array()
        return Cipher.getInstance("AES/CTR/NoPadding").apply {
            init(Cipher.DECRYPT_MODE, aesKey(bytes), IvParameterSpec(counter))
        }
    }
}
