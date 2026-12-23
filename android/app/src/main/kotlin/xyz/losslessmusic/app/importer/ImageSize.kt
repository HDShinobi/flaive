package xyz.losslessmusic.app.importer

/**
 * Reads a picture's dimensions from its header, without decoding it. Anything a decoder
 * might read differently is refused, so a file cannot show one size here and another there.
 */
internal object ImageSize {
    /** Total pixels of a JPEG or PNG, or null when [bytes] is neither. */
    fun pixels(bytes: ByteArray): Long? = png(bytes) ?: jpeg(bytes)

    private fun png(b: ByteArray): Long? {
        val signature = intArrayOf(0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A)
        if (b.size < 24 || signature.indices.any { u8(b, it) != signature[it] }) return null
        // The header must come first: a 13-byte IHDR chunk.
        if (u16(b, 8) != 0 || u16(b, 10) != 13 || u16(b, 12) != 0x4948 || u16(b, 14) != 0x4452) return null
        val width = u16(b, 16).toLong() shl 16 or u16(b, 18).toLong()
        val height = u16(b, 20).toLong() shl 16 or u16(b, 22).toLong()
        // PNG allows 31 bits per side, so the product fits in a Long.
        return if (width shr 31 == 0L && height shr 31 == 0L) width * height else null
    }

    private fun jpeg(b: ByteArray): Long? {
        if (b.size < 4 || u16(b, 0) != 0xFFD8) return null
        var at = 2
        while (at + 9 <= b.size) {
            if (u8(b, at) != 0xFF) return null
            val marker = u8(b, at + 1)
            if (marker == 0xFF) { // padding
                at++
                continue
            }
            // Frame headers, except the three codes in that range with another meaning.
            if (marker in 0xC0..0xCF && marker !in setOf(0xC4, 0xC8, 0xCC)) {
                return u16(b, at + 5).toLong() * u16(b, at + 7)
            }
            // Markers without a length, and image data before any frame header.
            if (marker <= 0x01 || marker in 0xD0..0xDA) return null
            val length = u16(b, at + 2)
            if (length < 2) return null
            at += 2 + length
        }
        return null
    }

    private fun u8(b: ByteArray, at: Int) = b[at].toInt() and 0xFF
    private fun u16(b: ByteArray, at: Int) = u8(b, at) shl 8 or u8(b, at + 1)
}
