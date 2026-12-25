package xyz.losslessmusic.app

import org.junit.Assert.assertEquals
import org.junit.Test

class Mp4FlacUnwrapperTest {
    @Test fun onlyKnownEndingsAreTakenFromTheSource() {
        assertEquals(".mp4", Mp4FlacUnwrapper.outputEnding("mp4"))
        assertEquals(".m4a", Mp4FlacUnwrapper.outputEnding(" .M4A "))
        assertEquals(".flac", Mp4FlacUnwrapper.outputEnding(""))
        assertEquals(".flac", Mp4FlacUnwrapper.outputEnding("/../../x.sh"))
    }

    @Test fun decryptReadsLocalFilesThroughTheMovDemuxerOnly() {
        assertEquals(
            listOf(
                "-y", "-protocol_whitelist", "file", "-decryption_key", "k", "-f", "mov",
                "-i", "/a.m4a", "-map", "0:a:0", "-c", "copy", "/a.flac",
            ),
            Mp4FlacUnwrapper.decryptArguments("k", "/a.m4a", "/a.flac").toList(),
        )
    }
}
