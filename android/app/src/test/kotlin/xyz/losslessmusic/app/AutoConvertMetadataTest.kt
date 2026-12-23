package xyz.losslessmusic.app

import org.json.JSONObject
import org.junit.Assert.*
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File
import java.io.IOException

class AutoConvertMetadataTest {
    @get:Rule val temp = TemporaryFolder()
    @Test fun `cover URL from engine result fills only a missing request URL`() {
        val result = JSONObject().put("cover_url", "https://example.com/engine.jpg")
        val cover = "https://example.com/request.jpg"
        for (missing in listOf(JSONObject(), JSONObject().put("cover_url", " "),
            JSONObject().put("cover_url", JSONObject.NULL))) {
            assertEquals(result.getString("cover_url"),
                JSONObject(NonFlacMetadataEmbedder.withResultCover(missing.toString(), result)).getString("cover_url"))
        }
        val request = JSONObject().put("cover_url", cover).toString()
        assertEquals(request, NonFlacMetadataEmbedder.withResultCover(request, result))
    }

    @Test fun `non FLAC metadata preserves attached pictures or writes Opus picture comment`() {
        for (m4a in listOf(true, false)) {
            val args = NonFlacMetadataEmbedder.attachedPictureMetadataArgs("in", "out", emptyMap(), null, m4a)
            assertEquals("-map", args[args.indexOf("0:v?") - 1])
            assertEquals("copy", args[args.indexOf("-c:v") + 1])
            assertEquals("attached_pic", args[args.indexOf("-disposition:v") + 1])
            val replacement = NonFlacMetadataEmbedder.attachedPictureMetadataArgs(
                "in", "out", emptyMap(), "cover.jpg", m4a)
            assertTrue(replacement.contains("1:v"))
            assertFalse(replacement.contains("0:v?"))
        }
        val opusArgs = NonFlacMetadataEmbedder.opusMetadataArgs("in", "out", emptyMap(), "picture")
        assertTrue(opusArgs.contains("METADATA_BLOCK_PICTURE=picture"))
        assertFalse(opusArgs.contains("0:v?"))
    }

    @Test fun `unwrapped FLAC receives cover path while its temp file exists`() {
        val cover = temp.newFile("cover.jpg")
        val url = "https://example.com/cover.jpg"
        val request = JSONObject().put("cover_url", url).put("track_name", "Track")
        val success = """{"success":true}"""
        assertTrue(Mp4FlacUnwrapper.tagFlac("file.flac", request.toString(), { requested ->
            assertEquals(url, requested)
            cover.path
        }) { path, metadata ->
            assertEquals("file.flac", path)
            val fields = JSONObject(metadata)
            assertEquals("Track", fields.getString("title"))
            assertEquals(cover.path, fields.getString("cover_path"))
            assertTrue(cover.exists())
            success
        })
        assertFalse(cover.exists())

        request.put("embed_max_quality_cover", false)
        assertTrue(Mp4FlacUnwrapper.tagFlac("file.flac", request.toString(), { error("Cover disabled") }) { _, metadata ->
            assertFalse(JSONObject(metadata).has("cover_path"))
            success
        })
        request.put("embed_metadata", false)
        assertTrue(Mp4FlacUnwrapper.tagFlac("file.flac", request.toString(),
            { error("Metadata disabled") }, { _, _ -> error("Metadata disabled") }))
    }

    @Test fun `unwrapped FLAC clears excluded tags the container may carry`() {
        val request = JSONObject("""{"track_name":"Track","isrc":"I","genre":"G",
            "excluded_download_tags":["isrc","copyright","title"]}""")
        assertTrue(Mp4FlacUnwrapper.tagFlac("file.flac", request.toString(), { null }) { _, metadata ->
            val fields = JSONObject(metadata)
            assertEquals("", fields.getString("isrc"))
            assertEquals("", fields.getString("copyright"))
            assertEquals("G", fields.getString("genre"))
            assertEquals("Track", fields.getString("title"))
            """{"success":true}"""
        })
    }

    @Test fun `metadata ffmpeg failure is surfaced so auto conversion preserves source`() {
        val original = temp.newFile("song.converting.mp3").apply { writeText("audio") }
        val tagged = temp.newFile("tagged.mp3").apply { writeText("partial") }
        assertThrows(IOException::class.java) {
            NonFlacMetadataEmbedder.runAndReplace(emptyList(), tagged.path, original.path) { false }
        }
        assertEquals("audio", original.readText())
        assertFalse(tagged.exists())
    }
    @Test fun `M1 promotion failure preserves original and finished metadata output`() {
        val original = temp.newFile("song.m4a").apply { writeText("original") }
        val tagged = temp.newFile("tagged.m4a").apply { writeText("tagged") }
        assertThrows(IOException::class.java) {
            NonFlacMetadataEmbedder.runAndReplace(emptyList(), tagged.path, original.path,
                mover = { _, _, _ -> throw IOException("injected move failure") }) { true }
        }
        assertEquals("original", original.readText())
        assertEquals("tagged", tagged.readText())
    }
    @Test fun `metadata success promotes tagged file`() {
        val original = temp.newFile("song.converting.m4a").apply { writeText("audio") }
        val tagged = temp.newFile("tagged.m4a").apply { writeText("tagged audio") }
        NonFlacMetadataEmbedder.runAndReplace(emptyList(), tagged.path, original.path) { true }
        assertEquals("tagged audio", original.readText())
        assertFalse(tagged.exists())
    }
}
