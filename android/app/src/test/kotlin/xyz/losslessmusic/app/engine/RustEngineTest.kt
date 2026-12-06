package xyz.losslessmusic.app.engine

import org.json.JSONObject
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder
import java.io.File

class RustEngineTest {
    @get:Rule val tmp = TemporaryFolder()
    private lateinit var files: File
    private lateinit var ext: File
    private lateinit var data: File
    private lateinit var fake: FakeRustCore
    private var duringCreate: (() -> Unit)? = null
    private var creates = 0
    private var createArgs: List<String> = emptyList()
    private var failCreate: Exception? = null
    private lateinit var engine: RustEngine

    @Before fun setUp() {
        files = tmp.newFolder("files")
        ext = File(files, "extensions").apply { mkdirs() }
        data = File(files, "ext_data").apply { mkdirs() }
        fake = FakeRustCore()
        engine = RustEngine({ s, d, k, v, lp, lo ->
            creates++; createArgs = listOf(s, d, k, v, lp, lo); failCreate?.let { throw it }; duringCreate?.invoke(); fake
        }, files, readyTimeoutMs = 100)
    }

    private fun init() {
        engine.setExtensionStorageMasterKey("KEY")
        engine.initExtensionSystem(ext.path, data.path)
    }

    private inline fun <reified T : Throwable> assertThrows(block: () -> Unit): T {
        try { block() } catch (t: Throwable) { if (t is T) return t; throw t }
        fail("expected ${T::class.simpleName}"); throw IllegalStateException()
    }

    @Test fun `checkHiResAuthenticity forwards path and options`() {
        init()
        val options = "{\"max_seconds\":30}"
        assertEquals("{\"verdict\":\"authentic\"}", engine.checkHiResAuthenticity("/music/song.flac", options))
        assertEquals("hires:/music/song.flac:$options", fake.calls[fake.calls.size - 2])
        assertEquals("grant:/music", fake.calls[fake.calls.size - 3])
        assertEquals(0, fake.openLeases)
    }

    @Test fun `invokeExtensionAction forwards to invokeAction`() {
        init()
        fake.actionResult = "{\"success\":false,\"error\":\"denied\"}"
        assertEquals(fake.actionResult, engine.invokeExtensionAction("provider", "login"))
        assertEquals("invokeAction:provider:login", fake.calls.last())
    }

    @Test fun `getLibraryScanFailures returns failure list and preserves scan shape`() {
        init()
        assertEquals("[]", engine.scanLibraryFolder("/music"))
        assertEquals("[{\"path\":\"/music/bad.flac\",\"message\":\"bad header\"}]", engine.getLibraryScanFailures())
    }

    @Test fun `getLibraryScanFailures is empty before a scan or without failures`() {
        init()
        fake.scanProgress = "{}"
        assertEquals("[]", engine.getLibraryScanFailures())
        fake.scanProgress = "{\"is_complete\":true,\"failures\":[]}"
        assertEquals("[]", engine.getLibraryScanFailures())
    }

    @Test fun `hires exceptions release directory grant`() {
        init()
        fake.hiresThrows = IllegalStateException("invalid options")
        assertThrows<IllegalStateException> { engine.checkHiResAuthenticity("/music/song.flac", "bad") }
        assertEquals(0, fake.openLeases)
    }

    @Test fun `new engine entry points require initialization`() {
        assertThrows<IllegalStateException> { engine.checkHiResAuthenticity("/song.flac", "{}") }
        assertThrows<IllegalStateException> { engine.invokeExtensionAction("provider", "login") }
        assertThrows<IllegalStateException> { engine.getLibraryScanFailures() }
        assertThrows<IllegalStateException> { engine.reindexIsrc("/music", "ISRC", "/music/a.flac") }
        assertTrue(fake.calls.isEmpty())
    }

    @Test fun `reindexIsrc forwards arguments with scoped grant`() {
        init()
        engine.reindexIsrc("/music", "ISRC", "/music/new.flac")
        assertEquals(listOf("grant:/music", "addIsrc:/music:ISRC:/music/new.flac", "release"), fake.calls.takeLast(3))
    }

    @Test fun lyricsDefaultsReachFactory() {
        init()
        assertEquals(listOf("[]", "{}"), createArgs.takeLast(2))
    }

    @Test fun lyricsSettingsAreBufferedAtCreationAndAppliedAtRuntime() {
        engine.setLyricsProviders("[\"netease\"]")
        engine.setLyricsFetchOptions("{\"include_translation_netease\":true}")
        assertTrue(fake.calls.isEmpty())
        init()
        assertEquals(listOf("[\"netease\"]", "{\"include_translation_netease\":true}"), createArgs.takeLast(2))
        fake.calls.clear()
        engine.setLyricsProviders("[\"lrclib\"]")
        engine.setLyricsFetchOptions("{\"apple_elrc_word_sync\":true}")
        assertEquals(listOf("lyricsProviders:[\"lrclib\"]", "lyricsOptions:{\"apple_elrc_word_sync\":true}"), fake.calls)
    }

    @Test fun lyricsChangesDuringCreationAreReplayedBeforeReady() {
        duringCreate = {
            assertEquals(RustEngine.State.INITIALIZING, engine.state)
            engine.setLyricsProviders("[\"qqmusic\"]")
            engine.setLyricsFetchOptions("{\"multi_person_word_by_word\":false}")
        }
        init()
        assertEquals(listOf("[]", "{}"), createArgs.takeLast(2))
        assertTrue(fake.calls.contains("lyricsProviders:[\"qqmusic\"]"))
        assertTrue(fake.calls.contains("lyricsOptions:{\"multi_person_word_by_word\":false}"))
        assertEquals(RustEngine.State.READY, engine.state)
    }

    @Test fun malformedLyricsJsonDoesNotReplaceBufferedSettings() {
        assertThrows<Exception> { engine.setLyricsProviders("{") }
        assertThrows<Exception> { engine.setLyricsFetchOptions("[") }
        init()
        assertEquals(listOf("[]", "{}"), createArgs.takeLast(2))
    }

    // --- init state machine ---
    @Test fun initWithoutKeyThrowsGoMessage() {
        val e = assertThrows<IllegalStateException> { engine.initExtensionSystem(ext.path, data.path) }
        assertEquals(RustEngine.MISSING_KEY, e.message)
        assertEquals(0, creates)
    }

    @Test fun initConstructsOnceOnTheEngineRustCopyWithBaselineVersion() {
        init(); engine.initExtensionSystem(ext.path, data.path)
        assertEquals(1, creates)
        assertEquals(RustEngine.State.READY, engine.state)
        assertTrue(createArgs[0].endsWith("engine-rust/extensions"))
        assertTrue(createArgs[1].endsWith("engine-rust/ext_data"))
        assertEquals("KEY", createArgs[2]); assertEquals(EngineVersion.SPOTIFLAC_ENGINE_VERSION, createArgs[3])
    }

    @Test fun conflictingValuesAreRejectedInEveryState() {
        engine.setExtensionStorageMasterKey("KEY")
        assertThrows<IllegalStateException> { engine.setExtensionStorageMasterKey("OTHER") }
        engine.initExtensionSystem(ext.path, data.path)
        assertThrows<IllegalStateException> { engine.initExtensionSystem(File(files, "x").path, data.path) }
        assertThrows<IllegalStateException> { engine.setExtensionStorageMasterKey("OTHER") }
        engine.setExtensionStorageMasterKey("KEY") // same value is a no-op
    }

    @Test fun constructorFailureLeavesFailedStateAndRetrySucceeds() {
        failCreate = IllegalStateException("boom")
        engine.setExtensionStorageMasterKey("KEY")
        assertThrows<IllegalStateException> { engine.initExtensionSystem(ext.path, data.path) }
        assertEquals(RustEngine.State.FAILED, engine.state)
        val e = assertThrows<IllegalStateException> { engine.getInstalledExtensions() }
        assertTrue(e.message!!.startsWith(RustEngine.NOT_READY))
        failCreate = null
        engine.initExtensionSystem(ext.path, data.path)
        assertEquals(RustEngine.State.READY, engine.state)
    }

    @Test fun managerCallsBeforeInitTimeOutWithNotReady() {
        val e = assertThrows<IllegalStateException> { engine.getInstalledExtensions() }
        assertTrue(e.message!!.startsWith(RustEngine.NOT_READY))
    }

    @Test fun progressBeforeInitReturnsEmptyWithoutWaiting() {
        val t0 = System.nanoTime()
        assertEquals(RustJson.EMPTY_PROGRESS, engine.getAllDownloadProgress())
        assertTrue((System.nanoTime() - t0) / 1_000_000 < 50)
        engine.cancelDownload("x") // no-op, no throw
    }

    @Test fun preInitConfigIsBufferedAndAppliedAtConstruction() {
        val out = tmp.newFolder("music")
        engine.setDownloadFallbackProviderIds("[\"amazon\"]")
        engine.setDownloadDirectory(out.path)
        engine.allowDownloadDir(out.path)
        engine.setDownloadPriority("[\"qobuz-web\"]")
        engine.setMetadataPriority("[\"deezer\"]")
        assertEquals("[\"qobuz-web\"]", engine.getDownloadPriority())
        assertEquals(0, creates)
        init()
        assertTrue(fake.calls.contains("setFallbackProviders:amazon"))
        assertTrue(fake.calls.contains("setProviderPriority:download:qobuz-web"))
        assertTrue(fake.calls.contains("setProviderPriority:metadata:deezer"))
        assertTrue(fake.allowed.contains(out.canonicalPath))
        assertFalse(fake.allowed.contains(files.canonicalPath))
    }

    @Test fun settersAfterReadyApplyImmediatelyWithFullAllowList() {
        init()
        val a = tmp.newFolder("a"); val b = tmp.newFolder("b")
        engine.allowDownloadDir(a.path); engine.allowDownloadDir(b.path)
        assertTrue(fake.allowed.containsAll(listOf(a.canonicalPath, b.canonicalPath)))
        assertFalse(fake.allowed.contains(files.canonicalPath))
        engine.setDownloadFallbackProviderIds("")
        assertTrue(fake.calls.contains("setFallbackProviders:null"))
    }

    @Test fun failedSetDownloadDirectoryRollsBackAndLaterGoodDirectoryApplies() {
        init()
        val bad = File(files, "removed-card")
        val good = tmp.newFolder("good-download")
        fake.badDownloadDirs += bad.absolutePath

        assertThrows<IllegalStateException> { engine.setDownloadDirectory(bad.path) }
        engine.setDownloadDirectory(good.path)

        assertFalse(fake.allowed.contains(files.canonicalPath))
        assertTrue(fake.allowed.contains(good.canonicalPath))
        assertFalse(fake.allowed.contains(bad.absolutePath))
    }

    @Test fun failedAllowDownloadDirIsSwallowedAndDoesNotPoisonLaterUpdates() {
        init()
        val bad = File(files, "removed-card")
        val good = tmp.newFolder("good-allowed")
        fake.badDownloadDirs += bad.absolutePath

        engine.allowDownloadDir(bad.path)
        engine.allowDownloadDir(good.path)

        assertFalse(fake.allowed.contains(files.canonicalPath))
        assertTrue(fake.allowed.contains(good.canonicalPath))
        assertFalse(fake.allowed.contains(bad.absolutePath))
    }

    @Test fun badBufferedDownloadDirectoryIsDroppedDuringInit() {
        val goodBefore = tmp.newFolder("good-before")
        val bad = File(files, "removed-card")
        val goodAfter = tmp.newFolder("good-after")
        fake.badDownloadDirs += bad.absolutePath
        engine.setDownloadDirectory(goodBefore.path)
        engine.allowDownloadDir(bad.path)
        engine.setDownloadDirectory(goodAfter.path)

        init()

        assertEquals(RustEngine.State.READY, engine.state)
        assertTrue(fake.allowed.containsAll(listOf(goodBefore.canonicalPath, goodAfter.canonicalPath)))
        assertFalse(fake.allowed.contains(files.canonicalPath))
        assertFalse(fake.allowed.contains(bad.absolutePath))
    }

    @Test fun malformedPriorityJsonThrowsLikeGo() {
        init()
        assertThrows<Exception> { engine.setDownloadPriority("oops") }
    }

    @Test fun prioritiesUnwrapAfterReady() {
        init(); fake.priorities = "{\"download\":[\"amazon\"],\"metadata\":[\"deezer\"]}"
        assertEquals("[\"amazon\"]", engine.getDownloadPriority())
        assertEquals("[\"deezer\"]", engine.getMetadataPriority())
    }

    @Test fun loadExtensionsFromDirChecksTheInitDir() {
        init()
        engine.loadExtensionsFromDir(ext.path)
        assertTrue(fake.calls.contains("loadAll"))
        assertThrows<IllegalStateException> { engine.loadExtensionsFromDir(tmp.newFolder("other").path) }
    }

    @Test fun initWithoutDownloadDirsUsesEmptyAllowList() {
        init()
        assertEquals(emptyList<String>(), fake.allowed)
    }

    @Test fun loadReappliesBufferedPrioritiesAndFallbacksAfterLoadAll() {
        engine.setDownloadPriority("[\"qobuz-web\"]")
        engine.setMetadataPriority("[\"deezer\"]")
        engine.setDownloadFallbackProviderIds("[\"amazon\"]")
        init()
        fake.calls.clear()
        engine.loadExtensionsFromDir(ext.path)
        assertEquals(listOf("loadAll", "setProviderPriority:download:qobuz-web", "setProviderPriority:metadata:deezer", "setFallbackProviders:amazon"), fake.calls)
    }

    @Test fun setAppVersionIsIgnored() { engine.setAppVersion("0.10.0"); init(); assertEquals(EngineVersion.SPOTIFLAC_ENGINE_VERSION, createArgs[3]) }

    // --- methods ---
    private val outputDir: File get() = File(files, "Artist/Album")
    private fun downloadRequest(dir: File = outputDir) =
        JSONObject().put("output_dir", dir.path).put("download_root", dir.path)

    @Test fun missingDownloadRootFailsBeforeCreatingOutputDirectory() {
        init()
        val request = JSONObject().put("output_dir", outputDir.path)
        val result = JSONObject(engine.downloadByStrategy(request.toString()))
        assertFalse(result.getBoolean("success"))
        assertTrue(result.getString("error").contains("download root"))
        assertFalse(outputDir.exists())
        assertEquals(0, fake.leasesOpened)
        assertFalse(fake.calls.contains("download"))
    }

    @Test fun onlyDownloadCreatesMissingOutputDirectoryBeforeGrant() {
        init()
        fake.beforeGrant = { dirs ->
            check(dirs.all { File(it).isDirectory })
        }
        assertThrows<IllegalStateException> { engine.checkDuplicate(outputDir.path, "I") }
        assertFalse(outputDir.exists())
        assertThrows<IllegalStateException> { engine.readTrackMetadata(File(outputDir, "track.flac").path) }
        assertFalse(outputDir.exists())

        val result = engine.downloadByStrategy(downloadRequest().put("download_root", files.path).toString())
        assertTrue(JSONObject(result).getBoolean("success"))
        assertTrue(outputDir.isDirectory)
        assertEquals(0, fake.openLeases)
    }

    @Test fun outputDirectoryOutsideDownloadRootFailsBeforeCreation() {
        init()
        val root = tmp.newFolder("downloads")
        val outside = File(files, "outside")
        val request = JSONObject().put("output_dir", outside.path).put("download_root", root.path)
        val result = JSONObject(engine.downloadByStrategy(request.toString()))
        assertFalse(result.getBoolean("success"))
        assertFalse(outside.exists())
        assertEquals(0, fake.leasesOpened)
    }

    @Test fun outputDirectoryOccupiedByFileFailsBeforeGrant() {
        init()
        val occupied = tmp.newFile()
        val result = engine.downloadByStrategy(downloadRequest(occupied).toString())
        assertFalse(JSONObject(result).getBoolean("success"))
        assertFalse(fake.calls.contains("download"))
        assertEquals(0, fake.leasesOpened)
    }

    @Test fun metadataEditGrantsExistingCoverParentAndReleasesBothLeases() {
        init()
        val coverDir = tmp.newFolder("cover")
        val cover = File(coverDir, "cover.jpg").apply { writeText("picture") }
        val audio = File(files, "track.flac")
        engine.editFileMetadata(audio.path, JSONObject().put("cover_path", cover.path).toString())
        assertEquals(listOf("grant:${files.canonicalPath}", "grant:${coverDir.canonicalPath}",
            "edit:${audio.canonicalPath}", "release", "release"), fake.calls.takeLast(5))
        assertEquals(0, fake.openLeases)
    }

    @Test fun downloadGrantsOutputDirAndIndexesTheFile() {
        init()
        fake.downloadResult = JSONObject().put("success", true).put("isrc", "ISRC1")
            .put("file_path", File(outputDir, "a.flac").path).toString()
        val res = engine.downloadByStrategy(downloadRequest().put("item_id", "1").put("isrc", "REQ").toString())
        assertTrue(JSONObject(res).getBoolean("success"))
        assertTrue(fake.calls.contains("grant:${outputDir.canonicalPath}"))
        assertTrue(fake.calls.contains("addIsrc:${outputDir.path}:ISRC1:${outputDir.path}/a.flac"))
        assertEquals(0, fake.openLeases)
    }

    @Test fun postDownloadRunsInsideGrantAndReclassifiesPreflightFailure() {
        init()
        fake.calls.clear()
        val request = downloadRequest()
            .put("track_name", "One More Time").put("embed_lyrics", true)
            .put("embed_metadata", true).toString()
        fake.downloadResult = "{\"success\":true,\"file_path\":\"${outputDir.path}/new.flac\"}"

        assertTrue(JSONObject(engine.downloadByStrategy(request)).getBoolean("success"))
        assertEquals(
            listOf("grant:${outputDir.canonicalPath}", "download", "lyrics:One More Time", "embedLyrics:${outputDir.path}/new.flac", "release"),
            fake.calls.take(5),
        )
        assertEquals(0, fake.openLeases)

        fake.downloadResult = "{\"success\":false,\"error\":\"Could not start verification for amazon: network down\",\"error_type\":\"network\"}"
        val failed = JSONObject(engine.downloadByStrategy(request))
        assertEquals("Verification required for amazon but could not start it: network down", failed.getString("error"))
        assertEquals("verification_required", failed.getString("error_type"))
    }

    @Test fun inBandDownloadFailureIsReturnedUnchangedAndNotIndexed() {
        init(); fake.downloadResult = "{\"success\":false,\"error\":\"x\",\"error_type\":\"network\"}"
        val res = JSONObject(engine.downloadByStrategy(downloadRequest().toString()))
        assertFalse(res.getBoolean("success")); assertEquals("network", res.getString("error_type"))
        assertFalse(fake.calls.any { it.startsWith("addIsrc") })
    }

    @Test fun grantScopesAreReleasedOnEveryPath() {
        init()
        engine.downloadByStrategy(downloadRequest().toString())
        fake.downloadResult = "{\"success\":false}"; engine.downloadByStrategy(downloadRequest().toString())
        fake.downloadThrows = IllegalStateException("structural")
        val failed = JSONObject(engine.downloadByStrategy(downloadRequest().toString()))
        assertFalse(failed.getBoolean("success"))
        assertEquals("unknown", failed.getString("error_type"))
        engine.scanLibraryFolder("/lib"); engine.checkDuplicate(outputDir.path, "I")
        assertEquals(0, fake.openLeases)
        assertTrue(fake.leasesOpened >= 5)
    }

    @Test fun thrownDownloadErrorReturnsUnknownFailure() {
        init(); fake.downloadThrows = IllegalStateException("network broke")
        val result = JSONObject(engine.downloadByStrategy(downloadRequest().toString()))
        assertFalse(result.getBoolean("success"))
        assertEquals("network broke", result.getString("error"))
        assertEquals("unknown", result.getString("error_type"))
        assertEquals(0, fake.openLeases)
    }

    @Test fun cancelledDownloadErrorReturnsCancelledFailure() {
        init(); fake.downloadThrows = IllegalStateException("Download Cancelled")
        val result = JSONObject(engine.downloadByStrategy(downloadRequest().toString()))
        assertFalse(result.getBoolean("success"))
        assertEquals("cancelled", result.getString("error_type"))
    }

    @Test fun downloadBeforeInitReturnsEngineNotReadyFailure() {
        val result = JSONObject(engine.downloadByStrategy("{}"))
        assertFalse(result.getBoolean("success"))
        assertTrue(result.getString("error").startsWith(RustEngine.NOT_READY))
        assertEquals("engine_not_ready", result.getString("error_type"))
    }

    @Test fun malformedDownloadRequestReturnsInBandFailure() {
        init()
        val result = JSONObject(engine.downloadByStrategy("not json"))
        assertFalse(result.getBoolean("success"))
        assertEquals("unknown", result.getString("error_type"))
    }

    @Test fun checkDuplicateUsesGoShape() {
        init(); fake.isrcPath = "/out/a.flac"
        val r = JSONObject(engine.checkDuplicate("/out", "I"))
        assertTrue(r.getBoolean("exists")); assertEquals("/out/a.flac", r.getString("filepath"))
    }

    @Test fun audioQualityIsRemapped() {
        init()
        val q = JSONObject(engine.getAudioQuality(File(tmp.root, "x.flac").path))
        assertEquals(16, q.getInt("bit_depth")); assertEquals(44100, q.getInt("sample_rate"))
    }

    @Test fun progressAndCancelDelegateAfterReady() {
        init()
        assertTrue(JSONObject(engine.getAllDownloadProgress()).getJSONObject("items").has("a"))
        engine.cancelDownload("a"); assertTrue(fake.calls.contains("cancel:a"))
    }

    @Test fun findUrlHandlerNeverThrowsAndMapsNull() {
        init(); fake.findResult = null
        assertEquals("", engine.findUrlHandler("https://x"))
    }

    @Test fun reEnrichCanonicalisesFilePathUnlessPreview() {
        init()
        val f = File(tmp.root, "d/../song.flac")
        engine.reEnrichFile(JSONObject().put("file_path", f.path).toString())
        val recorded = fake.calls.single { it.startsWith("reenrich:") }.removePrefix("reenrich:")
        assertEquals(File(tmp.root, "song.flac").canonicalPath, JSONObject(recorded).getString("file_path"))
    }

    @Test fun coverCacheKeepsOneLease() {
        init()
        engine.setLibraryCoverCacheDir(tmp.newFolder("c1").path)
        engine.setLibraryCoverCacheDir(tmp.newFolder("c2").path)
        assertEquals(1, fake.openLeases)
    }

    @Test fun blankCoverCacheDirDoesNotOpenLease() {
        init()
        engine.setLibraryCoverCacheDir("  ")
        assertEquals(0, fake.openLeases)
        assertFalse(fake.calls.any { it.startsWith("grant:") || it.startsWith("coverCache:") })
    }

    @Test fun rootAndBlankPathsDoNotOpenScopedLeases() {
        init()
        engine.scanLibraryFolder("/")
        engine.checkDuplicate("", "I")
        engine.getAudioQuality("/song.flac")
        assertEquals(0, fake.leasesOpened)
        assertFalse(fake.calls.any { it.startsWith("grant:") })
    }

    // --- session grant (R-P2) ---
    @Test fun sessionGrantSuccessPeeksGrantsAndCompletes() {
        init()
        assertEquals("qobuz-web", engine.completeSessionGrant("nonce", "grant"))
        assertEquals(listOf("resolve:nonce", "setSessionGrant:qobuz-web", "invokeAction:qobuz-web:completeGrant", "consume:nonce"), fake.calls.takeLast(4))
    }

    @Test fun sessionGrantUnknownStateFailsWithoutExtensionId() {
        init(); fake.resolveResult = { throw IllegalStateException("unknown state") }
        val e = assertThrows<SessionGrantFailure> { engine.completeSessionGrant("bad", "g") }
        assertNull(e.extensionId)
    }

    @Test fun sessionGrantCompleteGrantFailureCarriesExtensionId() {
        init(); fake.actionResult = "{\"success\":false,\"error\":\"denied\"}"
        val e = assertThrows<SessionGrantFailure> { engine.completeSessionGrant("nonce", "g") }
        assertEquals("qobuz-web", e.extensionId)
        assertFalse(fake.calls.any { it.startsWith("consume:") })
    }

    @Test fun sessionGrantConsumeFailureDoesNotFailGrant() {
        init(); fake.consumeThrows = IllegalStateException("consume failed")
        assertEquals("qobuz-web", engine.completeSessionGrant("nonce", "g"))
        assertTrue(fake.calls.contains("consume:nonce"))
    }
}
