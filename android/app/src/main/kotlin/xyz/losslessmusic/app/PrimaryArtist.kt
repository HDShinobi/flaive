package xyz.losslessmusic.app

/**
 * First credited artist, as the engine writes it to FLAC (`primary_artist` in
 * rust_backend/crates/core/src/tags/write/artists.rs), so FFmpeg-tagged formats match.
 */
internal object PrimaryArtist {
    // Group names that hold a separator. test/artist_group_names_test.dart keeps
    // this list equal to the engine's.
    private val groupNames = listOf(
        "Above & Beyond",
        "Belle & Sebastian",
        "Blood, Sweat & Tears",
        "Brooks & Dunn",
        "Chase & Status",
        "Crosby, Stills & Nash",
        "Crosby, Stills, Nash & Young",
        "Daryl Hall & John Oates",
        "Earth, Wind & Fire",
        "Echo & the Bunnymen",
        "Emerson, Lake & Palmer",
        "Hall & Oates",
        "Iron & Wine",
        "Kool & the Gang",
        "Mumford & Sons",
        "Peter, Paul and Mary",
        "Peter, Paul & Mary",
        "Sam & Dave",
        "Simon & Garfunkel",
        "Sly & the Family Stone",
        "Tyler, the Creator",
    )

    // Android's \s is ASCII-only without UNICODE_CHARACTER_CLASS, which ICU rejects.
    private const val SPACE = "[\\s\\p{Z}]"
    private const val SEPARATOR = "$SPACE*[,;\\x00]$SPACE*|$SPACE+&$SPACE+|$SPACE+x$SPACE+" +
        "|$SPACE+(?:feat(?:uring|ured|ure)?|ft|with)\\.?(?:$SPACE+|$)"
    private val separator = Regex(SEPARATOR, RegexOption.IGNORE_CASE)
    private val leadingGroup = Regex(
        groupNames.sortedByDescending { it.length }.joinToString("|", "^(?:", ")(?=$|$SEPARATOR)") { name ->
            name.split(", ").joinToString("$SPACE*,$SPACE*") { part ->
                part.split(" & ").joinToString("$SPACE+&$SPACE+") { Regex.escape(it) }
            }
        },
        RegexOption.IGNORE_CASE,
    )

    fun of(value: String): String {
        val trimmed = value.trim()
        return leadingGroup.find(trimmed)?.value
            ?: trimmed.split(separator).firstOrNull { it.isNotBlank() }?.trim()
            ?: trimmed
    }
}
