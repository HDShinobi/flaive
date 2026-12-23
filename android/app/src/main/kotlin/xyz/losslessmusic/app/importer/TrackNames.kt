package xyz.losslessmusic.app.importer

/** Song details guessed from where a file sits, for the list only. The file keeps its own tags. */
internal data class GuessedTrack(
    val title: String, val artist: String, val album: String?, val track: Int?, val disc: Int?)

internal object TrackNames {
    private val DISC_FOLDER = Regex("""(?:cd|dis[ck]|đĩa)\s*[-_.]?\s*(\d{1,2})(?:\D.*)?""", RegexOption.IGNORE_CASE)
    private val DISC_AND_TRACK = Regex("""(\d{1,2})-(\d{2,3})[\s._-]+(\D.*)""")
    private val TRACK = Regex("""[\[(]?(\d{1,3})[])]?[\s._-]+(.+)""")
    private val PAIR = Regex("""(.+?)\s+[-–—]\s+(.+)""")
    private val VARIOUS = setOf("va", "v.a", "v.a.", "various", "various artists", "nhiều ca sĩ")

    fun isDiscFolder(name: String): Boolean = DISC_FOLDER.matches(name.trim())

    fun guess(path: String): GuessedTrack {
        val folders = path.split('/').dropLast(1)
        val disc = folders.lastOrNull()?.let { DISC_FOLDER.matchEntire(it.trim()) }?.groupValues?.get(1)?.toInt()
        val albumFolder = folders.lastOrNull { !isDiscFolder(it) }?.trim()?.ifEmpty { null }
        val pair = albumFolder?.let(PAIR::matchEntire)?.takeIf { it.groupValues[1].any(Char::isLetter) }
        val albumArtist = pair?.groupValues?.get(1)?.trim()

        val stem = path.substringAfterLast('/').substringBeforeLast('.').replace('_', ' ').trim()
        val numbered = DISC_AND_TRACK.matchEntire(stem)
        val (fileDisc, track, rest) = if (numbered != null) {
            Triple(numbered.groupValues[1].toInt(), numbered.groupValues[2].toInt(), numbered.groupValues[3])
        } else {
            val match = TRACK.matchEntire(stem)
            Triple(null, match?.groupValues?.get(1)?.toInt(), match?.groupValues?.get(2) ?: stem)
        }
        val named = PAIR.matchEntire(rest.trim())
        val first = named?.groupValues?.get(1)?.trim()
        // "Song - Live" in an artist's own album is one title, not artist and title.
        val split = first != null &&
            (albumArtist == null || albumArtist.lowercase() in VARIOUS || first.equals(albumArtist, ignoreCase = true))
        return GuessedTrack(
            title = (if (split) named.groupValues[2] else rest).trim().ifEmpty { stem },
            artist = if (split) first else albumArtist.orEmpty(),
            album = pair?.groupValues?.get(2)?.trim() ?: albumFolder,
            track = track, disc = disc ?: fileDisc,
        )
    }

    /** Orders "2" before "10". */
    val naturalOrder: Comparator<String> = Comparator { a, b ->
        val left = chunks(a)
        val right = chunks(b)
        for (i in 0 until minOf(left.size, right.size)) {
            val x = left[i]
            val y = right[i]
            val order = if (x[0].isDigit() && y[0].isDigit()) {
                x.toBigInteger().compareTo(y.toBigInteger())
            } else {
                x.compareTo(y, ignoreCase = true)
            }
            if (order != 0) return@Comparator order
        }
        if (left.size != right.size) left.size - right.size else a.compareTo(b)
    }

    private fun chunks(text: String) = Regex("""[0-9]+|[^0-9]+""").findAll(text).map { it.value }.toList()

    /** One folder or file name that is safe on the phone's storage. Never empty, "." or "..". */
    fun safeName(name: String): String {
        val clean = name.map { if (it.isISOControl() || it in "\\/:*?\"<>|") ' ' else it }.joinToString("")
            .replace(Regex("""\s+"""), " ").trim(' ', '.')
        if (clean.isEmpty()) return "_"
        // File systems count bytes: keep the extension and room for a suffix.
        val extension = clean.substringAfterLast('.', "").takeIf { it.length in 1..5 }?.let { ".$it" }.orEmpty()
        var stem = clean.removeSuffix(extension)
        while ((stem + extension).toByteArray().size > 200) {
            stem = stem.dropLast(if (stem.last().isLowSurrogate()) 2 else 1)
        }
        return stem.trimEnd() + extension
    }
}
