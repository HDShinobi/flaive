// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Flaive';

  @override
  String get tabSearch => 'Search';

  @override
  String get tabQueue => 'Queue';

  @override
  String get tabServer => 'Server';

  @override
  String get tabLibrary => 'Library';

  @override
  String get tabSettings => 'Settings';

  @override
  String get sourcesTitle => 'Sources & Extensions';

  @override
  String get tabInstalled => 'Installed';

  @override
  String get tabDiscover => 'Discover';

  @override
  String get tabPriority => 'Priority';

  @override
  String get noExtensions => 'No sources yet. Add one in Discover.';

  @override
  String get comingSoon => 'Coming soon';

  @override
  String get permissions => 'Permissions';

  @override
  String get permNetwork => 'Network';

  @override
  String get permStorage => 'Local storage';

  @override
  String get permFile => 'File write';

  @override
  String get removeExtension => 'Remove extension';

  @override
  String get settings => 'Settings';

  @override
  String sourcesInUse(int count) {
    return 'using $count sources';
  }

  @override
  String get enabled => 'Enabled';

  @override
  String get disabled => 'Disabled';

  @override
  String get extNotFound => 'Extension not found';

  @override
  String get permNone => 'No special permissions';

  @override
  String get aggregatorSource => 'Aggregator source';

  @override
  String get changeAggregator => 'Change';

  @override
  String get install => 'Install';

  @override
  String get installed => 'Installed';

  @override
  String get installing => 'Installing...';

  @override
  String get allCategories => 'All';

  @override
  String get catDownload => 'Download';

  @override
  String get catMetadata => 'Metadata';

  @override
  String get catLyrics => 'Lyrics';

  @override
  String get discoverEmpty => 'No extensions yet. Check the aggregator source.';

  @override
  String get discoverError => 'Could not load list. Check the source/URL.';

  @override
  String get changeAggregatorTitle => 'Change aggregator source';

  @override
  String get aggregatorUrlHint => 'Paste repos.json URL';

  @override
  String get save => 'Save';

  @override
  String get cancel => 'Cancel';

  @override
  String get installFailed => 'Install failed';

  @override
  String get invalidUrl => 'Invalid URL';

  @override
  String get priorityIntro => 'Best-source tries each in this order.';

  @override
  String get groupDownload => 'Download';

  @override
  String get groupMetadata => 'Metadata';

  @override
  String get priorityEmpty => 'No sources for this group yet.';

  @override
  String get searchHint => 'Search songs, albums...';

  @override
  String get searchEmpty => 'No results.';

  @override
  String get searchNoSources => 'No sources yet. Install one in Discover.';

  @override
  String get searchError => 'Search failed.';

  @override
  String get download => 'Download';

  @override
  String get downloadStarted => 'Added to queue';

  @override
  String get downloadFailed => 'Download failed';

  @override
  String get queueViewQueue => 'View Queue';

  @override
  String get queueEmpty => 'No downloads yet.';

  @override
  String get libraryEmpty => 'No downloads yet.';

  @override
  String libraryCount(int count) {
    return '$count files';
  }

  @override
  String get refresh => 'Refresh';

  @override
  String get libraryError => 'Could not load library.';

  @override
  String get unitMb => 'MB';

  @override
  String get queueError => 'Could not load queue.';

  @override
  String get settingAskBeforeDownload => 'Choose source before download';

  @override
  String get settingAskBeforeDownloadDesc =>
      'Show a sheet to pick source and quality for each download';

  @override
  String get downloadSheetSource => 'Source';

  @override
  String get downloadSheetQuality => 'Quality';

  @override
  String get downloadCta => 'Download';

  @override
  String get downloadSheetNoSources =>
      'No download source yet. Install one in Discover.';

  @override
  String get queueStatusQueued => 'In queue';

  @override
  String get queueStatusFailed => 'Failed · tap to retry';

  @override
  String get queueStatusCancelled => 'Cancelled · tap to download again';

  @override
  String get queueDownloadAnyway => 'Download anyway';

  @override
  String get queueAlreadyInLibrary => 'Already in library';

  @override
  String get queueStatusDone => 'Verified · in Library';

  @override
  String get queueStatusFinalizing => 'Writing metadata...';

  @override
  String get libraryAll => 'All';

  @override
  String get libraryAlbums => 'Albums';

  @override
  String get librarySingles => 'Singles';

  @override
  String get serveBannerTitle => 'Serving via DLNA';

  @override
  String serveBannerSubtitle(int count) {
    return '$count tracks to other devices';
  }

  @override
  String discLabel(int number) {
    return 'Disc $number';
  }

  @override
  String albumTrackCount(int count) {
    return '$count tracks';
  }

  @override
  String get verifiedLossless => 'Genuine lossless';

  @override
  String get verifiedUnknown => 'Not verified';

  @override
  String get verifiedSpectrumNote =>
      'Illustrative spectrum. Full analysis coming.';

  @override
  String get verdictLossless => 'Lossless — looks genuine';

  @override
  String get verdictSuspect => 'Suspect lossy (low spectral cutoff)';

  @override
  String get verdictLossy => 'Lossy format';

  @override
  String get verdictInconclusive => 'Inconclusive';

  @override
  String get verdictHeuristicNote =>
      'Heuristic from the frequency spectrum — for reference only.';

  @override
  String get settingCheckUpdate => 'Check for updates';

  @override
  String get updateAvailableTitle => 'Update available';

  @override
  String updateNewVersionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get updateDownloadInstall => 'Download & install';

  @override
  String get updateLater => 'Later';

  @override
  String get updateDownloading => 'Downloading…';

  @override
  String get updateChecking => 'Checking for updates…';

  @override
  String get updateUpToDate => 'You\'re on the latest version';

  @override
  String get updateFailed => 'Update failed. Please try again later.';

  @override
  String get filterAll => 'All';

  @override
  String get filterSong => 'Songs';

  @override
  String get filterArtist => 'Artists';

  @override
  String get filterAlbum => 'Albums';

  @override
  String get openingArtist => 'Opening artist…';

  @override
  String get openingAlbum => 'Opening album…';

  @override
  String get entityNotFound => 'Couldn\'t find details to open';

  @override
  String get manageEdit => 'Edit metadata';

  @override
  String get manageReEnrich => 'Re-enrich (refetch tags)';

  @override
  String get manageReplayGain => 'Scan ReplayGain';

  @override
  String get manageConvert => 'Convert format';

  @override
  String get manageDelete => 'Delete from device';

  @override
  String get replayGainStarted => 'Scanning loudness…';

  @override
  String get replayGainDone => 'ReplayGain tags written';

  @override
  String get replayGainFailed => 'ReplayGain scan failed';

  @override
  String get convertSheetTitle => 'Convert format';

  @override
  String get convertBitrateLabel => 'Bitrate';

  @override
  String get convertStarted => 'Converting…';

  @override
  String get convertDone => 'Converted';

  @override
  String get convertFailed => 'Conversion failed';

  @override
  String get commonConvert => 'Convert';

  @override
  String get editSheetTitle => 'Edit metadata';

  @override
  String get editFieldTitle => 'Title';

  @override
  String get editFieldArtist => 'Artist';

  @override
  String get editFieldAlbum => 'Album';

  @override
  String get editFieldAlbumArtist => 'Album artist';

  @override
  String get editFieldYear => 'Year';

  @override
  String get editFieldGenre => 'Genre';

  @override
  String get editFieldTrack => 'Track #';

  @override
  String get commonSave => 'Save';

  @override
  String get editSaved => 'Metadata saved';

  @override
  String get editFailed => 'Could not save metadata';

  @override
  String get deleteConfirmTitle => 'Delete this track?';

  @override
  String get deleteConfirmBody =>
      'The file will be permanently removed from this device.';

  @override
  String get commonDelete => 'Delete';

  @override
  String get deleteDone => 'Track deleted';

  @override
  String get reEnrichStarted => 'Refetching metadata…';

  @override
  String get reEnrichDone => 'Metadata refreshed';

  @override
  String get reEnrichFailed => 'Re-enrich failed';

  @override
  String get statFormat => 'Format';

  @override
  String get statSize => 'Size';

  @override
  String get statBitDepth => 'Bit depth';

  @override
  String get statSampleRate => 'Sample rate';

  @override
  String get statBitrate => 'Bitrate';

  @override
  String get verifiedServeTitle => 'Serve to other devices';

  @override
  String get serverRunning => 'Running';

  @override
  String get serverStopped => 'Stopped';

  @override
  String get serverStart => 'Start server';

  @override
  String get serverStop => 'Stop server';

  @override
  String get serverAddress => 'Address';

  @override
  String get serverFolder => 'Served folder';

  @override
  String get serverHint =>
      'Find this device in your DLNA player (PureBit, UAPP, Poweramp).';

  @override
  String get serverCopied => 'Address copied';

  @override
  String selectionCount(int count) {
    return '$count selected';
  }

  @override
  String batchSkippedDownloaded(int count) {
    return 'Skipped $count already downloaded';
  }

  @override
  String get alreadyInDownloadQueue => 'Already in queue';

  @override
  String get saveFolderCoverTitle => 'Save album cover as folder.jpg';

  @override
  String batchSkippedQueued(int count) {
    return 'Skipped $count already queued';
  }

  @override
  String get queueServerBusy => 'The server is busy. Try again shortly.';

  @override
  String get queueClockSkew =>
      'Check the date and time on your phone, then try again.';

  @override
  String get queueRateLimited => 'Too many requests. Try again later.';

  @override
  String get queueTransferPending =>
      'The server is still preparing this song. Try again shortly.';

  @override
  String queueNotFoundOnProvider(String provider) {
    return 'Not found on $provider';
  }

  @override
  String queueNotFoundOnSources(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Not found on $count sources',
      one: 'Not found on 1 source',
    );
    return '$_temp0';
  }

  @override
  String queueTriedProvider(String provider) {
    return 'Tried $provider';
  }

  @override
  String queueSourcesTried(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Tried $count sources',
      one: 'Tried 1 source',
    );
    return '$_temp0';
  }

  @override
  String batchAddedToQueue(int count) {
    return 'Queued $count for download';
  }

  @override
  String get selectionClear => 'Clear';

  @override
  String get loadingSharedLink => 'Loading shared link...';

  @override
  String get shareUrlNotRecognized => 'Link not recognized';

  @override
  String get extensionVerificationOpened =>
      'Opened the browser to verify this source — the download continues once you\'re done';

  @override
  String get extensionVerificationSucceeded =>
      'Verification complete — waiting songs will download now';

  @override
  String get extensionVerificationFailed =>
      'Verification failed — please try again';

  @override
  String get recentSearches => 'Recent searches';

  @override
  String get recentSearchesClear => 'Clear all';

  @override
  String get searchSourceAll => 'All';

  @override
  String get downloadAll => 'Download all';

  @override
  String get noTracksFound => 'No tracks found';

  @override
  String get viewArtist => 'View artist';

  @override
  String get viewAlbum => 'View album';

  @override
  String get artistPopular => 'Popular';

  @override
  String get artistAlbums => 'Albums';

  @override
  String get artistSingles => 'Singles & EPs';

  @override
  String artistMonthlyListeners(String count) {
    return '$count monthly listeners';
  }

  @override
  String get artistReleases => 'Releases';

  @override
  String get artistCompilations => 'Compilations';

  @override
  String artistSectionCount(String title, int count) {
    return '$title ($count)';
  }

  @override
  String get inLibrary => 'In Library';

  @override
  String get downloadOptionsAll => 'Download everything';

  @override
  String get downloadOptionsAlbumsOnly => 'Albums only';

  @override
  String get downloadOptionsSinglesOnly => 'Singles & EPs only';

  @override
  String get downloadOptionsSelect => 'Select albums';

  @override
  String get librarySearchHint => 'Search library…';

  @override
  String get libraryNoResults => 'No tracks match';

  @override
  String get settingDownloadFolder => 'Download folder';

  @override
  String get settingFolderLayout => 'Folder layout';

  @override
  String get settingFolderLayoutDesc =>
      'How downloads are grouped into folders';

  @override
  String get folderLayoutNone => 'Single folder';

  @override
  String get folderLayoutArtist => 'By artist';

  @override
  String get folderLayoutAlbum => 'By album';

  @override
  String get folderLayoutArtistAlbum => 'By artist, then album';

  @override
  String get settingEmbedMetadata => 'Embed metadata';

  @override
  String get settingEmbedMetadataDesc =>
      'Write tags (title, artist, year…) to downloaded files';

  @override
  String get settingEmbedCover => 'Embed cover art';

  @override
  String get settingEmbedCoverDesc => 'Include album artwork in file tags';

  @override
  String get settingEmbedLyrics => 'Embed lyrics';

  @override
  String get settingEmbedLyricsDesc => 'Include synced lyrics in file tags';

  @override
  String get lrcSidecarTitle => 'Write .lrc lyrics file';

  @override
  String get lrcSidecarSubtitle =>
      'Save synced lyrics next to each download for external players';

  @override
  String get settingDownloadFolderChange => 'Tap to change';

  @override
  String get settingDownloadFolderUpdated => 'Download folder updated';

  @override
  String get settingStoragePermissionTitle => 'Storage access needed';

  @override
  String get settingStoragePermissionBody =>
      'To save downloads to a folder you choose, allow \"All files access\" for Flaive in system settings.';

  @override
  String get settingStoragePermissionOpen => 'Open settings';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get fallbackSourcesTitle => 'Fallback sources';

  @override
  String get fallbackSourcesHeader =>
      'Unchecked sources are skipped during fallback.';

  @override
  String get homeFeedSourceTitle => 'Suggestions source';

  @override
  String get homeFeedSourceSubtitle =>
      'Extension that supplies the Search suggestions feed';

  @override
  String get homeFeedSourceAuto => 'Auto (first available)';

  @override
  String get homeFeedSourceOffLabel => 'Off';

  @override
  String queueDownloadedVia(String service) {
    return 'Downloaded via $service';
  }

  @override
  String queueDownloadedViaFallback(String service, String original) {
    return 'Downloaded via $service (fallback from $original)';
  }

  @override
  String get lyricsTitle => 'Lyrics';

  @override
  String get lyricsNotFound => 'No lyrics found for this track.';

  @override
  String get lyricsInstrumental => 'Instrumental track';

  @override
  String get viewLyrics => 'View lyrics';

  @override
  String get extensionVerificationHelpTitleManual => 'Verify this source';

  @override
  String get extensionVerificationHelpTitleWaiting =>
      'Waiting for verification';

  @override
  String get extensionVerificationHelpMessageManual =>
      'We couldn\'t open the browser automatically. Copy the link below and open it to finish verification, then try downloading again.';

  @override
  String get extensionVerificationHelpMessageWaiting =>
      'Finish the verification in your browser. If it says Verified but doesn\'t return here, tap Copy link on that page and paste it here. If the page didn\'t open, use the link below.';

  @override
  String get extensionVerificationCopyLink => 'Copy link';

  @override
  String get extensionVerificationPasteLink => 'Paste return link';

  @override
  String get extensionVerificationNoReturnLink =>
      'No return link on the clipboard. Tap Copy link on the verification page, then paste again.';

  @override
  String get extensionVerificationOpenBrowser => 'Open in browser';

  @override
  String get extensionVerificationClose => 'Close';

  @override
  String get extensionVerificationLinkCopied => 'Link copied';

  @override
  String extensionUpdatesAvailable(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count extension updates available',
      one: '1 extension update available',
    );
    return '$_temp0';
  }

  @override
  String get extensionUpdateAll => 'Update all';

  @override
  String extensionUpdateTo(String version) {
    return 'Update to v$version';
  }

  @override
  String extensionUpdateNote(String version) {
    return 'New version v$version available';
  }

  @override
  String get extensionUpdating => 'Updating extensions…';

  @override
  String get extensionUpdated => 'Extensions updated';

  @override
  String get extensionUpdateFailed => 'Update failed';

  @override
  String get previewPlay => 'Play preview';

  @override
  String get previewStop => 'Stop preview';

  @override
  String get previewUnavailable => 'Preview unavailable';

  @override
  String get onbNext => 'Next';

  @override
  String get onbSkip => 'Skip';

  @override
  String get onbLater => 'Later';

  @override
  String get onbGetStarted => 'Get started';

  @override
  String get onbWelcomeSubtitle =>
      'Download genuine lossless FLAC, right on your phone.';

  @override
  String get onbPrepTitle => 'Get ready to download';

  @override
  String get onbPrepDesc => 'Grant access and pick where to save — just once.';

  @override
  String get onbPermStorage => 'Storage access';

  @override
  String get onbPermStorageDesc => 'All files access';

  @override
  String get onbPermNotif => 'Notifications';

  @override
  String get onbPermNotifDesc => 'Background download progress';

  @override
  String get onbFolder => 'Download folder';

  @override
  String get onbGrant => 'Grant';

  @override
  String get onbEnable => 'Enable';

  @override
  String get onbChange => 'Change';

  @override
  String get onbChoose => 'Choose';

  @override
  String get onbSourcesTitle => 'Install a download source';

  @override
  String get onbSourcesDesc =>
      'Music comes from extensions — there are no built-in sources. Install at least one \'download\' source to get started.';

  @override
  String get onbSourcesStep1 =>
      'Open Settings → Sources & Extensions → Discover';

  @override
  String get onbSourcesStep2 =>
      'Filter by \'download\' and tap Install on a source';

  @override
  String get onbSourcesStep3 =>
      'Enable it; if its dot is amber, verify in the browser';

  @override
  String get onbSourcesOpen => 'Open Sources & Extensions';

  @override
  String get onbSourcesWarn =>
      'No download source yet — you can\'t download music until you add one.';

  @override
  String get onbVerifyTitle => 'Verify lossless';

  @override
  String get onbVerifyDesc =>
      'Analyze the frequency spectrum to catch fake lossless transcoded from MP3.';

  @override
  String get onbVerifyVerdictSub =>
      'Spectrum reaches 22 kHz with no cutoff wall';

  @override
  String get onbCastTitle => 'Play on your devices';

  @override
  String get onbCastDesc =>
      'Cast lossless music to a DLNA TV, speaker or amp on the same Wi-Fi.';

  @override
  String get onbCastExampleTv => 'Living room TV';

  @override
  String get onbCastExampleSpeaker => 'Bedroom speaker';

  @override
  String get onbCastPlaying => 'PLAYING';

  @override
  String get onbReady => 'All set — enjoy the music!';

  @override
  String requiresEngine(String version) {
    return 'Requires engine $version';
  }

  @override
  String get logsTitle => 'Logs';

  @override
  String get logsAll => 'All';

  @override
  String get logsWarnPlus => 'Warn+';

  @override
  String get logsError => 'Error';

  @override
  String get logsCopyAll => 'Copy all';

  @override
  String get logsClear => 'Clear';

  @override
  String get logsCopied => 'Logs copied';

  @override
  String get logsEmpty => 'No logs yet';

  @override
  String logsAppVersion(String version) {
    return 'App $version';
  }

  @override
  String logsEngineVersion(String version) {
    return 'Engine $version';
  }

  @override
  String get logsVersionUnavailable => 'App version unavailable';

  @override
  String get fileSettingsTitle => 'Filenames and artist tags';

  @override
  String get filenameTemplateTitle => 'Filename template';

  @override
  String get albumFolderTemplateTitle => 'Album folder template';

  @override
  String get artistTagModeTitle => 'Artist tag mode';

  @override
  String get artistTagJoined => 'Joined artists';

  @override
  String get artistTagSplitVorbis => 'Multiple values (Vorbis formats)';

  @override
  String get artistTagPrimary => 'Primary artist only';

  @override
  String get artistTagModeDescription =>
      'Multiple values writes separate artist values in FLAC, Ogg and Opus. Other formats use joined artists. Primary keeps only the first artist.';

  @override
  String get metadataSeparatorsDescription =>
      'Separators for downloaded tags. Empty keeps provider values. Use up to 16 characters without control characters.';

  @override
  String get separatorArtist => 'Artist separator';

  @override
  String get separatorAlbumArtist => 'Album artist separator';

  @override
  String get separatorComposer => 'Composer separator';

  @override
  String get separatorGenre => 'Genre separator';

  @override
  String get separatorOriginal => 'Keep provider values';

  @override
  String get separatorError =>
      'Use at most 16 characters, without control characters.';

  @override
  String get downloadTagsTitle => 'Tags to write';

  @override
  String get downloadTagsDescription =>
      'Turn off a tag to leave it out of new downloads. Files you already have are not changed.';

  @override
  String get downloadTagGenre => 'Genre';

  @override
  String get downloadTagComposer => 'Composer';

  @override
  String get downloadTagComment => 'Comment';

  @override
  String get downloadTagLabel => 'Record label';

  @override
  String get downloadTagCopyright => 'Copyright';

  @override
  String get downloadTagIsrcHint =>
      'Without it, some duplicates may be downloaded again.';

  @override
  String get templateDefault => 'Default (current behavior)';

  @override
  String get templateCustom => 'Custom';

  @override
  String get templatePlaceholderError =>
      'Use supported placeholders with matching braces.';

  @override
  String get templatePathError =>
      'Filename: no / or \\. Folders: relative paths only; no empty, . or .. segments.';

  @override
  String get templateEmptyError =>
      'Enter a template that produces a non-empty name (up to 1024 characters).';

  @override
  String get templatePlaceholders => 'Supported placeholders:';

  @override
  String templatePaddingHelp(String examples) {
    return 'Numeric padding: $examples (1–9 digits). Date uses the source release date.';
  }

  @override
  String get templateFolderHelp =>
      'Overrides folder layout. Separate folder levels with /. Metadata cannot add folder levels.';

  @override
  String get templateDiscSafety =>
      'For multi-disc albums, custom filenames without a disc placeholder automatically gain a disc- prefix. Tags remain the source for library titles with custom names.';

  @override
  String get templatePreviewSingle => 'Preview · single disc';

  @override
  String get templatePreviewMulti => 'Preview · multiple discs';

  @override
  String get queuePause => 'Pause queue';

  @override
  String get queueResume => 'Resume queue';

  @override
  String get queuePaused => 'Paused — current downloads will finish';

  @override
  String get queueWaitingWifi => 'Waiting for Wi-Fi';

  @override
  String get queueClearCompleted => 'Clear completed';

  @override
  String get queueRetryAllFailed => 'Retry all failed';

  @override
  String get settingSimultaneousDownloads => 'Simultaneous downloads';

  @override
  String get settingWifiOnly => 'Download on Wi-Fi only';

  @override
  String get settingWifiOnlyDescription =>
      'Wait for an unmetered Wi-Fi connection before starting new downloads.';

  @override
  String get lyricsSettingsTitle => 'Lyrics';

  @override
  String get lyricsSettingsDescription => 'Providers, fetch options and saving';

  @override
  String get lyricsProviderOrder => 'Provider order';

  @override
  String get lyricsProviderOrderDescription =>
      'Drag to reorder. At least one provider must stay enabled.';

  @override
  String get lyricsEngineDefaults => 'Use engine default order';

  @override
  String get lyricsSaveMode => 'Save lyrics';

  @override
  String get lyricsModeEmbed => 'Embed in audio file';

  @override
  String get lyricsModeExternal => 'Save as .lrc file';

  @override
  String get lyricsModeBoth => 'Embed and save .lrc';

  @override
  String get lyricsModeOff => 'Do not save';

  @override
  String get lyricsTranslation => 'NetEase translation';

  @override
  String get lyricsRomanization => 'NetEase romanization';

  @override
  String get lyricsMultiPerson => 'Separate singers in word-synced lyrics';

  @override
  String get lyricsPreferBestTiming => 'Prefer best-timed lyrics';

  @override
  String get lyricsPreferBestTimingSubtitle =>
      'When off, use the first lyrics found in provider order.';

  @override
  String get lyricsAppleWordSync => 'Apple Music word synchronization (ELRC)';

  @override
  String get lyricsMusixmatchLanguage => 'Musixmatch language';

  @override
  String get lyricsLanguageHint =>
      'Language code (e.g. vi, en); empty for automatic';

  @override
  String get lyricsSettingsError =>
      'Could not apply lyrics settings. Please try again.';

  @override
  String get downloadHistory => 'Download history';

  @override
  String get historyEmpty => 'No download history';

  @override
  String get historySearchHint => 'Search title or artist';

  @override
  String get historyRemove => 'Remove entry';

  @override
  String get historyOpenLocation => 'Open file location';

  @override
  String get historyLocationUnavailable => 'Could not open the file location';

  @override
  String get historyError => 'Could not load download history';

  @override
  String get historyDownloaded => 'Downloaded';

  @override
  String get historyNext => 'Next page';

  @override
  String get historyPrevious => 'Previous page';

  @override
  String get batchRefreshMetadata => 'Refresh metadata';

  @override
  String get batchRefreshAlbum => 'Refresh album';

  @override
  String get librarySelectAll => 'Select all';

  @override
  String get librarySelectAlbum => 'Select album';

  @override
  String get batchRefreshCancelled => 'Refresh cancelled';

  @override
  String get batchRefreshCancelling => 'Finishing current file…';

  @override
  String get batchRefreshDismiss => 'Close';

  @override
  String get batchRefreshErrors => 'View failures';

  @override
  String librarySelectedCount(int count) {
    return '$count selected';
  }

  @override
  String batchRefreshProgress(int completed, int total) {
    return 'Refreshing $completed/$total';
  }

  @override
  String batchRefreshSummary(int success, int total, int failed) {
    return '$success/$total refreshed · $failed failed';
  }

  @override
  String get reorganizeTitle => 'Reorganize downloaded files';

  @override
  String get reorganizeExisting => 'Apply to existing files…';

  @override
  String get reorganizeApply => 'Apply changes';

  @override
  String get reorganizeMoved => 'Moved';

  @override
  String get reorganizeSkipped => 'Skipped';

  @override
  String reorganizeFailed(String error) {
    return 'Failed: $error';
  }

  @override
  String get reorganizeReady => 'Will move';

  @override
  String get reorganizeUnchanged => 'Unchanged';

  @override
  String get reorganizeConflict => 'Conflict — skipped';

  @override
  String get reorganizeMissing => 'File missing — skipped';

  @override
  String get reorganizeUnsafe =>
      'Outside download root or unsafe path — skipped';

  @override
  String get reorganizeBusy =>
      'Wait for downloads and file updates to finish, then try again.';

  @override
  String get libraryBusyHint =>
      'Library busy. Wait for downloads or file updates to finish.';

  @override
  String get reorganizeCancelled => 'Cancelled. Completed moves are kept.';

  @override
  String reorganizePreview(int ready, int unchanged, int conflicts) {
    return '$ready to move · $unchanged unchanged · $conflicts conflicts. Review paths before applying. Only downloaded history files are included.';
  }

  @override
  String reorganizeProgress(int done, int total) {
    return 'Moving $done/$total';
  }

  @override
  String reorganizeSummary(int moved, int skipped) {
    return '$moved moved · $skipped skipped';
  }

  @override
  String reorganizeError(String error) {
    return 'Could not reorganize files: $error';
  }

  @override
  String get downloadRedownloadFakeHiRes => 'Re-download fake Hi-Res';

  @override
  String get downloadRedownloadFakeHiResSubtitle =>
      'Off by default. Check Hi-Res downloads and replace only when every audio sample is preserved. Keep the original if verification or processing fails';

  @override
  String get queueReplacedFakeHiRes => 'Replaced fake Hi-Res with CD quality';

  @override
  String get downloadAutoConvert => 'Auto-convert downloads';

  @override
  String get downloadAutoConvertSubtitle =>
      'Convert lossless downloads after verification. Caps only reduce resolution. Lossy formats and ALAC replace the original FLAC file.';

  @override
  String get downloadAutoConvertFormat => 'Output format';

  @override
  String get downloadAutoConvertMaxBitDepth => 'Maximum bit depth';

  @override
  String get downloadAutoConvertMaxSampleRate => 'Maximum sample rate';

  @override
  String get downloadAutoConvertKeepOriginal => 'Keep original';

  @override
  String get downloadAutoConvertBitrate => 'Bitrate';

  @override
  String get extSettingsTitle => 'Extension settings';

  @override
  String get extSettingsLoadFailed => 'Could not load extension settings';

  @override
  String get extSettingsSaveFailed => 'Could not save extension settings';

  @override
  String get extSettingNotSet => 'Not set';

  @override
  String get extSettingRequiredEmpty => 'Required value is empty';

  @override
  String get extSettingInvalidNumber => 'Enter a valid number';

  @override
  String get extActionFailed => 'Extension action failed';

  @override
  String get extAuthOpenFailed => 'Could not open sign-in URL';

  @override
  String get audioAnalysisSaveSpectrogram => 'Save Spectrogram';

  @override
  String audioAnalysisSpectrogramSaved(String fileName) {
    return 'Spectrogram saved to $fileName';
  }

  @override
  String get audioAnalysisSpectrogramSaveFailed => 'Could not save spectrogram';

  @override
  String get useAlbumArtistForFoldersTitle => 'Use album artist for folders';

  @override
  String get usePrimaryArtistOnlyTitle => 'Use primary artist only';

  @override
  String get filterContributingArtistsInAlbumArtistTitle =>
      'Filter contributing album artists';

  @override
  String get filterContributingArtistsInAlbumArtistHelp =>
      'Keep only the primary album artist in folders and metadata.';

  @override
  String get separateSinglesTitle => 'Separate singles';

  @override
  String get albumFolderStructureTitle => 'Album folder structure';

  @override
  String get albumFolderArtistAlbum => 'Albums / Artist / Album; Singles';

  @override
  String get albumFolderArtistYearAlbum =>
      'Albums / Artist / [Year] Album; Singles';

  @override
  String get albumFolderAlbumOnly => 'Albums / Album; Singles';

  @override
  String get albumFolderYearAlbum => 'Albums / [Year] Album; Singles';

  @override
  String get albumFolderArtistAlbumSingles =>
      'Artist / Album; Artist / Singles';

  @override
  String get albumFolderArtistAlbumFlat => 'Artist / Album; singles in Artist';

  @override
  String get singleFilenameTemplateTitle => 'Single filename template';

  @override
  String get folderRulesSinglePreview => 'Single release preview';

  @override
  String get createPlaylistFolderTitle => 'Create playlist folder';

  @override
  String get folderLayoutPlaylist => 'Playlist';

  @override
  String get exportM3u8 => 'Export M3U8';

  @override
  String playlistExportDone(int count, int total) {
    return 'Exported $count of $total tracks';
  }

  @override
  String get playlistExportFailed => 'Could not export M3U8';

  @override
  String copyServiceLink(String service) {
    return 'Copy $service link';
  }

  @override
  String copiedServiceLink(String service) {
    return 'Copied $service link';
  }

  @override
  String get historyFindMoved => 'Find moved downloads';

  @override
  String get historyFindMovedDescription =>
      'Find files moved with the download folder. Folder layout and filenames must be unchanged.';

  @override
  String historyFindMovedResult(int relinked, int missing) {
    return 'Relinked $relinked; still missing: $missing.';
  }

  @override
  String get librarySort => 'Sort library';

  @override
  String get librarySortTitle => 'Title';

  @override
  String get librarySortSizeDesc => 'File size (largest first)';

  @override
  String get librarySortSizeAsc => 'File size (smallest first)';

  @override
  String libraryScanFailureCount(int count) {
    return '$count files could not be read';
  }

  @override
  String get queueEmptyTitle => 'Nothing downloading yet';

  @override
  String get queueEmptyBody =>
      'Search for a song or album, or paste a link. Every download is spectrum-checked.';

  @override
  String get queueEmptyAction => 'Search songs';

  @override
  String get settingsGroupSources => 'Sources';

  @override
  String get settingsGroupDownloads => 'Downloads';

  @override
  String get settingsGroupQuality => 'Quality & verification';

  @override
  String get settingsGroupApp => 'Application';

  @override
  String get aboutTitle => 'About';

  @override
  String get aboutLicenses => 'Licenses';

  @override
  String get aboutGitHub => 'GitHub';

  @override
  String get linkOpenFailed => 'Could not open link';

  @override
  String get sourcesCompact => 'sources';

  @override
  String get serverConnectFrom => 'CONNECT FROM';

  @override
  String get serverHelpDlna => 'TVs and speakers connect via DLNA.';

  @override
  String verdictCutoff(String value) {
    return 'Cutoff $value';
  }

  @override
  String get archiveQualityHigh => 'High';

  @override
  String get archiveQualityLight => 'Light';

  @override
  String get archiveStreamOnly =>
      'Archive.org lets you play this song but not download it';

  @override
  String get importTitle => 'Import from link';

  @override
  String get importHint => 'Link or 1234-5678 code';

  @override
  String get importPaste => 'Paste and open';

  @override
  String get importHelp =>
      'Paste a Google Drive, transfer.it or Archive.org link, or a Downcode code. Songs inside a .zip or .rar are listed without downloading the whole file.';

  @override
  String get importLoading => 'Reading the song list...';

  @override
  String get importDownloadAll => 'Download all';

  @override
  String get importDownloadAlbum => 'Download album';

  @override
  String importAlbumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count albums',
      one: '1 album',
    );
    return '$_temp0';
  }

  @override
  String get importAlbumReading => 'Reading the song list...';

  @override
  String get importAlbumRetry => 'Try again';

  @override
  String importAlbumsFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count albums could not be read',
      one: '1 album could not be read',
    );
    return '$_temp0';
  }

  @override
  String get importSelectAll => 'Select all';

  @override
  String get importErrorGeneric => 'Could not open this link';

  @override
  String get importErrorNetwork => 'Connection problem. Try again.';

  @override
  String get importErrorNotFound =>
      'This link or code does not exist or was removed.';

  @override
  String get importErrorPrivate =>
      'This link is not public. Ask the owner to share it with anyone who has the link.';

  @override
  String get importErrorQuota =>
      'This file reached its download limit. Try again later.';

  @override
  String get importErrorExpired => 'This link has expired.';

  @override
  String get importErrorPassword => 'Links with a password are not supported.';

  @override
  String get importErrorLocked => 'A password is needed to open this.';

  @override
  String get importErrorWrongPassword => 'Wrong password.';

  @override
  String get importEnterPassword => 'Enter password';

  @override
  String get importPasswordHint => 'Archive password';

  @override
  String get importPasswordNote =>
      'A correct password is also tried on the other albums.';

  @override
  String get importUnlock => 'Open';

  @override
  String get importErrorUnsupported =>
      'This link or file type is not supported.';

  @override
  String get importErrorCorrupt => 'The file is damaged or incomplete.';

  @override
  String get importErrorStorage =>
      'Not enough free space to download and unpack this album.';

  @override
  String get importErrorEmpty => 'No songs found here.';

  @override
  String get importErrorNeedsArchive =>
      'Install the Archive.org source in Settings to open this link.';

  @override
  String importSongCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String importSkipped(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items could not be read',
      one: '1 item could not be read',
    );
    return '$_temp0';
  }

  @override
  String get whatsNewTitle => 'What\'s new';

  @override
  String get whatsNewDone => 'Done';

  @override
  String get whatsNewImportTitle => 'Import music from a link';

  @override
  String get whatsNewImportBody =>
      'Paste a Google Drive, transfer.it or Downcode link to download its songs.';

  @override
  String get whatsNewTagsTitle => 'Choose tags for downloads';

  @override
  String get whatsNewTagsBody =>
      'Decide what information is written to your music files.';

  @override
  String get whatsNewLookTitle => 'A new look';

  @override
  String get whatsNewLookBody =>
      'Large cover art on Search, albums, artists and the queue.';

  @override
  String get whatsNewCancelTitle => 'Cleaner cancelling';

  @override
  String get whatsNewCancelBody =>
      'Cancel a song and it stops at once, ready to download again.';

  @override
  String get whatsNewSourcesTitle => 'Works with the latest sources';

  @override
  String get whatsNewSourcesBody =>
      'Open Settings › Sources & Extensions to update the ones you use.';

  @override
  String get whatsNewAlbumsTitle => 'Download whole albums from links';

  @override
  String get whatsNewAlbumsBody => 'Password-protected archives work too.';

  @override
  String get whatsNewFixes => 'Bug fixes and better stability.';

  @override
  String get trackRedownload => 'Download again';

  @override
  String albumMinutes(int count) {
    return '$count min';
  }

  @override
  String libraryCountSize(int count, String size) {
    return '$count tracks · $size';
  }

  @override
  String get feedOpenAlbum => 'Open album';

  @override
  String get feedOpenArtist => 'Open artist';

  @override
  String get feedOpenPlaylist => 'Open playlist';

  @override
  String get loading => 'Loading';
}
