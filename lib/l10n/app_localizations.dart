import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_vi.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('vi'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'Flaive'**
  String get appTitle;

  /// No description provided for @tabSearch.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get tabSearch;

  /// No description provided for @tabQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get tabQueue;

  /// No description provided for @tabServer.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get tabServer;

  /// No description provided for @tabLibrary.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get tabLibrary;

  /// No description provided for @tabSettings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get tabSettings;

  /// No description provided for @sourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Sources & Extensions'**
  String get sourcesTitle;

  /// No description provided for @tabInstalled.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get tabInstalled;

  /// No description provided for @tabDiscover.
  ///
  /// In en, this message translates to:
  /// **'Discover'**
  String get tabDiscover;

  /// No description provided for @tabPriority.
  ///
  /// In en, this message translates to:
  /// **'Priority'**
  String get tabPriority;

  /// No description provided for @noExtensions.
  ///
  /// In en, this message translates to:
  /// **'No sources yet. Add one in Discover.'**
  String get noExtensions;

  /// No description provided for @comingSoon.
  ///
  /// In en, this message translates to:
  /// **'Coming soon'**
  String get comingSoon;

  /// No description provided for @permissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissions;

  /// No description provided for @permNetwork.
  ///
  /// In en, this message translates to:
  /// **'Network'**
  String get permNetwork;

  /// No description provided for @permStorage.
  ///
  /// In en, this message translates to:
  /// **'Local storage'**
  String get permStorage;

  /// No description provided for @permFile.
  ///
  /// In en, this message translates to:
  /// **'File write'**
  String get permFile;

  /// No description provided for @removeExtension.
  ///
  /// In en, this message translates to:
  /// **'Remove extension'**
  String get removeExtension;

  /// No description provided for @settings.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get settings;

  /// No description provided for @sourcesInUse.
  ///
  /// In en, this message translates to:
  /// **'using {count} sources'**
  String sourcesInUse(int count);

  /// No description provided for @enabled.
  ///
  /// In en, this message translates to:
  /// **'Enabled'**
  String get enabled;

  /// No description provided for @disabled.
  ///
  /// In en, this message translates to:
  /// **'Disabled'**
  String get disabled;

  /// No description provided for @extNotFound.
  ///
  /// In en, this message translates to:
  /// **'Extension not found'**
  String get extNotFound;

  /// No description provided for @permNone.
  ///
  /// In en, this message translates to:
  /// **'No special permissions'**
  String get permNone;

  /// No description provided for @aggregatorSource.
  ///
  /// In en, this message translates to:
  /// **'Aggregator source'**
  String get aggregatorSource;

  /// No description provided for @changeAggregator.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get changeAggregator;

  /// No description provided for @install.
  ///
  /// In en, this message translates to:
  /// **'Install'**
  String get install;

  /// No description provided for @installed.
  ///
  /// In en, this message translates to:
  /// **'Installed'**
  String get installed;

  /// No description provided for @installing.
  ///
  /// In en, this message translates to:
  /// **'Installing...'**
  String get installing;

  /// No description provided for @allCategories.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get allCategories;

  /// No description provided for @catDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get catDownload;

  /// No description provided for @catMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get catMetadata;

  /// No description provided for @catLyrics.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get catLyrics;

  /// No description provided for @discoverEmpty.
  ///
  /// In en, this message translates to:
  /// **'No extensions yet. Check the aggregator source.'**
  String get discoverEmpty;

  /// No description provided for @discoverError.
  ///
  /// In en, this message translates to:
  /// **'Could not load list. Check the source/URL.'**
  String get discoverError;

  /// No description provided for @changeAggregatorTitle.
  ///
  /// In en, this message translates to:
  /// **'Change aggregator source'**
  String get changeAggregatorTitle;

  /// No description provided for @aggregatorUrlHint.
  ///
  /// In en, this message translates to:
  /// **'Paste repos.json URL'**
  String get aggregatorUrlHint;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @installFailed.
  ///
  /// In en, this message translates to:
  /// **'Install failed'**
  String get installFailed;

  /// No description provided for @invalidUrl.
  ///
  /// In en, this message translates to:
  /// **'Invalid URL'**
  String get invalidUrl;

  /// No description provided for @priorityIntro.
  ///
  /// In en, this message translates to:
  /// **'Best-source tries each in this order.'**
  String get priorityIntro;

  /// No description provided for @groupDownload.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get groupDownload;

  /// No description provided for @groupMetadata.
  ///
  /// In en, this message translates to:
  /// **'Metadata'**
  String get groupMetadata;

  /// No description provided for @priorityEmpty.
  ///
  /// In en, this message translates to:
  /// **'No sources for this group yet.'**
  String get priorityEmpty;

  /// No description provided for @searchHint.
  ///
  /// In en, this message translates to:
  /// **'Search songs, albums...'**
  String get searchHint;

  /// No description provided for @searchEmpty.
  ///
  /// In en, this message translates to:
  /// **'No results.'**
  String get searchEmpty;

  /// No description provided for @searchNoSources.
  ///
  /// In en, this message translates to:
  /// **'No sources yet. Install one in Discover.'**
  String get searchNoSources;

  /// No description provided for @searchError.
  ///
  /// In en, this message translates to:
  /// **'Search failed.'**
  String get searchError;

  /// No description provided for @download.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get download;

  /// No description provided for @downloadStarted.
  ///
  /// In en, this message translates to:
  /// **'Added to queue'**
  String get downloadStarted;

  /// No description provided for @downloadFailed.
  ///
  /// In en, this message translates to:
  /// **'Download failed'**
  String get downloadFailed;

  /// No description provided for @queueViewQueue.
  ///
  /// In en, this message translates to:
  /// **'View Queue'**
  String get queueViewQueue;

  /// No description provided for @queueEmpty.
  ///
  /// In en, this message translates to:
  /// **'No downloads yet.'**
  String get queueEmpty;

  /// No description provided for @libraryEmpty.
  ///
  /// In en, this message translates to:
  /// **'No downloads yet.'**
  String get libraryEmpty;

  /// No description provided for @libraryCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files'**
  String libraryCount(int count);

  /// No description provided for @refresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// No description provided for @libraryError.
  ///
  /// In en, this message translates to:
  /// **'Could not load library.'**
  String get libraryError;

  /// No description provided for @unitMb.
  ///
  /// In en, this message translates to:
  /// **'MB'**
  String get unitMb;

  /// No description provided for @queueError.
  ///
  /// In en, this message translates to:
  /// **'Could not load queue.'**
  String get queueError;

  /// No description provided for @settingAskBeforeDownload.
  ///
  /// In en, this message translates to:
  /// **'Choose source before download'**
  String get settingAskBeforeDownload;

  /// No description provided for @settingAskBeforeDownloadDesc.
  ///
  /// In en, this message translates to:
  /// **'Show a sheet to pick source and quality for each download'**
  String get settingAskBeforeDownloadDesc;

  /// No description provided for @downloadSheetSource.
  ///
  /// In en, this message translates to:
  /// **'Source'**
  String get downloadSheetSource;

  /// No description provided for @downloadSheetQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get downloadSheetQuality;

  /// No description provided for @downloadCta.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get downloadCta;

  /// No description provided for @downloadSheetNoSources.
  ///
  /// In en, this message translates to:
  /// **'No download source yet. Install one in Discover.'**
  String get downloadSheetNoSources;

  /// No description provided for @queueStatusQueued.
  ///
  /// In en, this message translates to:
  /// **'In queue'**
  String get queueStatusQueued;

  /// No description provided for @queueStatusFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed · tap to retry'**
  String get queueStatusFailed;

  /// No description provided for @queueStatusCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled · tap to download again'**
  String get queueStatusCancelled;

  /// No description provided for @queueDownloadAnyway.
  ///
  /// In en, this message translates to:
  /// **'Download anyway'**
  String get queueDownloadAnyway;

  /// No description provided for @queueAlreadyInLibrary.
  ///
  /// In en, this message translates to:
  /// **'Already in library'**
  String get queueAlreadyInLibrary;

  /// No description provided for @queueStatusDone.
  ///
  /// In en, this message translates to:
  /// **'Verified · in Library'**
  String get queueStatusDone;

  /// No description provided for @queueStatusFinalizing.
  ///
  /// In en, this message translates to:
  /// **'Writing metadata...'**
  String get queueStatusFinalizing;

  /// No description provided for @libraryAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get libraryAll;

  /// No description provided for @libraryAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get libraryAlbums;

  /// No description provided for @librarySingles.
  ///
  /// In en, this message translates to:
  /// **'Singles'**
  String get librarySingles;

  /// No description provided for @serveBannerTitle.
  ///
  /// In en, this message translates to:
  /// **'Serving via DLNA'**
  String get serveBannerTitle;

  /// No description provided for @serveBannerSubtitle.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks to other devices'**
  String serveBannerSubtitle(int count);

  /// No description provided for @discLabel.
  ///
  /// In en, this message translates to:
  /// **'Disc {number}'**
  String discLabel(int number);

  /// No description provided for @albumTrackCount.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks'**
  String albumTrackCount(int count);

  /// No description provided for @verifiedLossless.
  ///
  /// In en, this message translates to:
  /// **'Genuine lossless'**
  String get verifiedLossless;

  /// No description provided for @verifiedUnknown.
  ///
  /// In en, this message translates to:
  /// **'Not verified'**
  String get verifiedUnknown;

  /// No description provided for @verifiedSpectrumNote.
  ///
  /// In en, this message translates to:
  /// **'Illustrative spectrum. Full analysis coming.'**
  String get verifiedSpectrumNote;

  /// No description provided for @verdictLossless.
  ///
  /// In en, this message translates to:
  /// **'Lossless — looks genuine'**
  String get verdictLossless;

  /// No description provided for @verdictSuspect.
  ///
  /// In en, this message translates to:
  /// **'Suspect lossy (low spectral cutoff)'**
  String get verdictSuspect;

  /// No description provided for @verdictLossy.
  ///
  /// In en, this message translates to:
  /// **'Lossy format'**
  String get verdictLossy;

  /// No description provided for @verdictInconclusive.
  ///
  /// In en, this message translates to:
  /// **'Inconclusive'**
  String get verdictInconclusive;

  /// No description provided for @verdictHeuristicNote.
  ///
  /// In en, this message translates to:
  /// **'Heuristic from the frequency spectrum — for reference only.'**
  String get verdictHeuristicNote;

  /// No description provided for @settingCheckUpdate.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get settingCheckUpdate;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Update available'**
  String get updateAvailableTitle;

  /// No description provided for @updateNewVersionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String updateNewVersionLabel(String version);

  /// No description provided for @updateDownloadInstall.
  ///
  /// In en, this message translates to:
  /// **'Download & install'**
  String get updateDownloadInstall;

  /// No description provided for @updateLater.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get updateLater;

  /// No description provided for @updateDownloading.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get updateDownloading;

  /// No description provided for @updateChecking.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get updateChecking;

  /// No description provided for @updateUpToDate.
  ///
  /// In en, this message translates to:
  /// **'You\'re on the latest version'**
  String get updateUpToDate;

  /// No description provided for @updateFailed.
  ///
  /// In en, this message translates to:
  /// **'Update failed. Please try again later.'**
  String get updateFailed;

  /// No description provided for @filterAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get filterAll;

  /// No description provided for @filterSong.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get filterSong;

  /// No description provided for @filterArtist.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get filterArtist;

  /// No description provided for @filterAlbum.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get filterAlbum;

  /// No description provided for @openingArtist.
  ///
  /// In en, this message translates to:
  /// **'Opening artist…'**
  String get openingArtist;

  /// No description provided for @openingAlbum.
  ///
  /// In en, this message translates to:
  /// **'Opening album…'**
  String get openingAlbum;

  /// No description provided for @entityNotFound.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t find details to open'**
  String get entityNotFound;

  /// No description provided for @manageEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata'**
  String get manageEdit;

  /// No description provided for @manageReEnrich.
  ///
  /// In en, this message translates to:
  /// **'Re-enrich (refetch tags)'**
  String get manageReEnrich;

  /// No description provided for @manageReplayGain.
  ///
  /// In en, this message translates to:
  /// **'Scan ReplayGain'**
  String get manageReplayGain;

  /// No description provided for @manageConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert format'**
  String get manageConvert;

  /// No description provided for @manageDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete from device'**
  String get manageDelete;

  /// No description provided for @replayGainStarted.
  ///
  /// In en, this message translates to:
  /// **'Scanning loudness…'**
  String get replayGainStarted;

  /// No description provided for @replayGainDone.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain tags written'**
  String get replayGainDone;

  /// No description provided for @replayGainFailed.
  ///
  /// In en, this message translates to:
  /// **'ReplayGain scan failed'**
  String get replayGainFailed;

  /// No description provided for @convertSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Convert format'**
  String get convertSheetTitle;

  /// No description provided for @convertBitrateLabel.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get convertBitrateLabel;

  /// No description provided for @convertStarted.
  ///
  /// In en, this message translates to:
  /// **'Converting…'**
  String get convertStarted;

  /// No description provided for @convertDone.
  ///
  /// In en, this message translates to:
  /// **'Converted'**
  String get convertDone;

  /// No description provided for @convertFailed.
  ///
  /// In en, this message translates to:
  /// **'Conversion failed'**
  String get convertFailed;

  /// No description provided for @commonConvert.
  ///
  /// In en, this message translates to:
  /// **'Convert'**
  String get commonConvert;

  /// No description provided for @editSheetTitle.
  ///
  /// In en, this message translates to:
  /// **'Edit metadata'**
  String get editSheetTitle;

  /// No description provided for @editFieldTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get editFieldTitle;

  /// No description provided for @editFieldArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get editFieldArtist;

  /// No description provided for @editFieldAlbum.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get editFieldAlbum;

  /// No description provided for @editFieldAlbumArtist.
  ///
  /// In en, this message translates to:
  /// **'Album artist'**
  String get editFieldAlbumArtist;

  /// No description provided for @editFieldYear.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get editFieldYear;

  /// No description provided for @editFieldGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get editFieldGenre;

  /// No description provided for @editFieldTrack.
  ///
  /// In en, this message translates to:
  /// **'Track #'**
  String get editFieldTrack;

  /// No description provided for @commonSave.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @editSaved.
  ///
  /// In en, this message translates to:
  /// **'Metadata saved'**
  String get editSaved;

  /// No description provided for @editFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save metadata'**
  String get editFailed;

  /// No description provided for @deleteConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete this track?'**
  String get deleteConfirmTitle;

  /// No description provided for @deleteConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'The file will be permanently removed from this device.'**
  String get deleteConfirmBody;

  /// No description provided for @commonDelete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// No description provided for @deleteDone.
  ///
  /// In en, this message translates to:
  /// **'Track deleted'**
  String get deleteDone;

  /// No description provided for @reEnrichStarted.
  ///
  /// In en, this message translates to:
  /// **'Refetching metadata…'**
  String get reEnrichStarted;

  /// No description provided for @reEnrichDone.
  ///
  /// In en, this message translates to:
  /// **'Metadata refreshed'**
  String get reEnrichDone;

  /// No description provided for @reEnrichFailed.
  ///
  /// In en, this message translates to:
  /// **'Re-enrich failed'**
  String get reEnrichFailed;

  /// No description provided for @statFormat.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get statFormat;

  /// No description provided for @statSize.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get statSize;

  /// No description provided for @statBitDepth.
  ///
  /// In en, this message translates to:
  /// **'Bit depth'**
  String get statBitDepth;

  /// No description provided for @statSampleRate.
  ///
  /// In en, this message translates to:
  /// **'Sample rate'**
  String get statSampleRate;

  /// No description provided for @statBitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get statBitrate;

  /// No description provided for @verifiedServeTitle.
  ///
  /// In en, this message translates to:
  /// **'Serve to other devices'**
  String get verifiedServeTitle;

  /// No description provided for @serverRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get serverRunning;

  /// No description provided for @serverStopped.
  ///
  /// In en, this message translates to:
  /// **'Stopped'**
  String get serverStopped;

  /// No description provided for @serverStart.
  ///
  /// In en, this message translates to:
  /// **'Start server'**
  String get serverStart;

  /// No description provided for @serverStop.
  ///
  /// In en, this message translates to:
  /// **'Stop server'**
  String get serverStop;

  /// No description provided for @serverAddress.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get serverAddress;

  /// No description provided for @serverFolder.
  ///
  /// In en, this message translates to:
  /// **'Served folder'**
  String get serverFolder;

  /// No description provided for @serverHint.
  ///
  /// In en, this message translates to:
  /// **'Find this device in your DLNA player (PureBit, UAPP, Poweramp).'**
  String get serverHint;

  /// No description provided for @serverCopied.
  ///
  /// In en, this message translates to:
  /// **'Address copied'**
  String get serverCopied;

  /// No description provided for @selectionCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String selectionCount(int count);

  /// No description provided for @batchSkippedDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Skipped {count} already downloaded'**
  String batchSkippedDownloaded(int count);

  /// No description provided for @alreadyInDownloadQueue.
  ///
  /// In en, this message translates to:
  /// **'Already in queue'**
  String get alreadyInDownloadQueue;

  /// No description provided for @saveFolderCoverTitle.
  ///
  /// In en, this message translates to:
  /// **'Save album cover as folder.jpg'**
  String get saveFolderCoverTitle;

  /// No description provided for @batchSkippedQueued.
  ///
  /// In en, this message translates to:
  /// **'Skipped {count} already queued'**
  String batchSkippedQueued(int count);

  /// No description provided for @queueServerBusy.
  ///
  /// In en, this message translates to:
  /// **'The server is busy. Try again shortly.'**
  String get queueServerBusy;

  /// No description provided for @queueClockSkew.
  ///
  /// In en, this message translates to:
  /// **'Check the date and time on your phone, then try again.'**
  String get queueClockSkew;

  /// No description provided for @queueRateLimited.
  ///
  /// In en, this message translates to:
  /// **'Too many requests. Try again later.'**
  String get queueRateLimited;

  /// No description provided for @queueTransferPending.
  ///
  /// In en, this message translates to:
  /// **'The server is still preparing this song. Try again shortly.'**
  String get queueTransferPending;

  /// No description provided for @queueNotFoundOnProvider.
  ///
  /// In en, this message translates to:
  /// **'Not found on {provider}'**
  String queueNotFoundOnProvider(String provider);

  /// No description provided for @queueNotFoundOnSources.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Not found on 1 source} other{Not found on {count} sources}}'**
  String queueNotFoundOnSources(int count);

  /// No description provided for @queueTriedProvider.
  ///
  /// In en, this message translates to:
  /// **'Tried {provider}'**
  String queueTriedProvider(String provider);

  /// No description provided for @queueSourcesTried.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{Tried 1 source} other{Tried {count} sources}}'**
  String queueSourcesTried(int count);

  /// No description provided for @batchAddedToQueue.
  ///
  /// In en, this message translates to:
  /// **'Queued {count} for download'**
  String batchAddedToQueue(int count);

  /// No description provided for @selectionClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get selectionClear;

  /// Snackbar shown when resolving a shared music URL
  ///
  /// In en, this message translates to:
  /// **'Loading shared link...'**
  String get loadingSharedLink;

  /// Shown when a shared URL cannot be resolved to tracks
  ///
  /// In en, this message translates to:
  /// **'Link not recognized'**
  String get shareUrlNotRecognized;

  /// Snackbar shown when a browser tab opens for an extension's signed-session verification
  ///
  /// In en, this message translates to:
  /// **'Opened the browser to verify this source — the download continues once you\'re done'**
  String get extensionVerificationOpened;

  /// Snackbar shown when an extension's browser verification succeeds
  ///
  /// In en, this message translates to:
  /// **'Verification complete — waiting songs will download now'**
  String get extensionVerificationSucceeded;

  /// Snackbar shown when an extension's browser verification fails
  ///
  /// In en, this message translates to:
  /// **'Verification failed — please try again'**
  String get extensionVerificationFailed;

  /// No description provided for @recentSearches.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get recentSearches;

  /// No description provided for @recentSearchesClear.
  ///
  /// In en, this message translates to:
  /// **'Clear all'**
  String get recentSearchesClear;

  /// No description provided for @searchSourceAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get searchSourceAll;

  /// No description provided for @downloadAll.
  ///
  /// In en, this message translates to:
  /// **'Download all'**
  String get downloadAll;

  /// No description provided for @noTracksFound.
  ///
  /// In en, this message translates to:
  /// **'No tracks found'**
  String get noTracksFound;

  /// No description provided for @viewArtist.
  ///
  /// In en, this message translates to:
  /// **'View artist'**
  String get viewArtist;

  /// No description provided for @viewAlbum.
  ///
  /// In en, this message translates to:
  /// **'View album'**
  String get viewAlbum;

  /// No description provided for @artistPopular.
  ///
  /// In en, this message translates to:
  /// **'Popular'**
  String get artistPopular;

  /// No description provided for @artistAlbums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get artistAlbums;

  /// No description provided for @artistSingles.
  ///
  /// In en, this message translates to:
  /// **'Singles & EPs'**
  String get artistSingles;

  /// No description provided for @artistMonthlyListeners.
  ///
  /// In en, this message translates to:
  /// **'{count} monthly listeners'**
  String artistMonthlyListeners(String count);

  /// No description provided for @artistReleases.
  ///
  /// In en, this message translates to:
  /// **'Releases'**
  String get artistReleases;

  /// No description provided for @artistCompilations.
  ///
  /// In en, this message translates to:
  /// **'Compilations'**
  String get artistCompilations;

  /// No description provided for @artistSectionCount.
  ///
  /// In en, this message translates to:
  /// **'{title} ({count})'**
  String artistSectionCount(String title, int count);

  /// No description provided for @inLibrary.
  ///
  /// In en, this message translates to:
  /// **'In Library'**
  String get inLibrary;

  /// No description provided for @downloadOptionsAll.
  ///
  /// In en, this message translates to:
  /// **'Download everything'**
  String get downloadOptionsAll;

  /// No description provided for @downloadOptionsAlbumsOnly.
  ///
  /// In en, this message translates to:
  /// **'Albums only'**
  String get downloadOptionsAlbumsOnly;

  /// No description provided for @downloadOptionsSinglesOnly.
  ///
  /// In en, this message translates to:
  /// **'Singles & EPs only'**
  String get downloadOptionsSinglesOnly;

  /// No description provided for @downloadOptionsSelect.
  ///
  /// In en, this message translates to:
  /// **'Select albums'**
  String get downloadOptionsSelect;

  /// No description provided for @librarySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search library…'**
  String get librarySearchHint;

  /// No description provided for @libraryNoResults.
  ///
  /// In en, this message translates to:
  /// **'No tracks match'**
  String get libraryNoResults;

  /// No description provided for @settingDownloadFolder.
  ///
  /// In en, this message translates to:
  /// **'Download folder'**
  String get settingDownloadFolder;

  /// No description provided for @settingFolderLayout.
  ///
  /// In en, this message translates to:
  /// **'Folder layout'**
  String get settingFolderLayout;

  /// No description provided for @settingFolderLayoutDesc.
  ///
  /// In en, this message translates to:
  /// **'How downloads are grouped into folders'**
  String get settingFolderLayoutDesc;

  /// No description provided for @folderLayoutNone.
  ///
  /// In en, this message translates to:
  /// **'Single folder'**
  String get folderLayoutNone;

  /// No description provided for @folderLayoutArtist.
  ///
  /// In en, this message translates to:
  /// **'By artist'**
  String get folderLayoutArtist;

  /// No description provided for @folderLayoutAlbum.
  ///
  /// In en, this message translates to:
  /// **'By album'**
  String get folderLayoutAlbum;

  /// No description provided for @folderLayoutArtistAlbum.
  ///
  /// In en, this message translates to:
  /// **'By artist, then album'**
  String get folderLayoutArtistAlbum;

  /// No description provided for @settingEmbedMetadata.
  ///
  /// In en, this message translates to:
  /// **'Embed metadata'**
  String get settingEmbedMetadata;

  /// No description provided for @settingEmbedMetadataDesc.
  ///
  /// In en, this message translates to:
  /// **'Write tags (title, artist, year…) to downloaded files'**
  String get settingEmbedMetadataDesc;

  /// No description provided for @settingEmbedCover.
  ///
  /// In en, this message translates to:
  /// **'Embed cover art'**
  String get settingEmbedCover;

  /// No description provided for @settingEmbedCoverDesc.
  ///
  /// In en, this message translates to:
  /// **'Include album artwork in file tags'**
  String get settingEmbedCoverDesc;

  /// No description provided for @settingEmbedLyrics.
  ///
  /// In en, this message translates to:
  /// **'Embed lyrics'**
  String get settingEmbedLyrics;

  /// No description provided for @settingEmbedLyricsDesc.
  ///
  /// In en, this message translates to:
  /// **'Include synced lyrics in file tags'**
  String get settingEmbedLyricsDesc;

  /// No description provided for @lrcSidecarTitle.
  ///
  /// In en, this message translates to:
  /// **'Write .lrc lyrics file'**
  String get lrcSidecarTitle;

  /// No description provided for @lrcSidecarSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Save synced lyrics next to each download for external players'**
  String get lrcSidecarSubtitle;

  /// No description provided for @settingDownloadFolderChange.
  ///
  /// In en, this message translates to:
  /// **'Tap to change'**
  String get settingDownloadFolderChange;

  /// No description provided for @settingDownloadFolderUpdated.
  ///
  /// In en, this message translates to:
  /// **'Download folder updated'**
  String get settingDownloadFolderUpdated;

  /// No description provided for @settingStoragePermissionTitle.
  ///
  /// In en, this message translates to:
  /// **'Storage access needed'**
  String get settingStoragePermissionTitle;

  /// No description provided for @settingStoragePermissionBody.
  ///
  /// In en, this message translates to:
  /// **'To save downloads to a folder you choose, allow \"All files access\" for Flaive in system settings.'**
  String get settingStoragePermissionBody;

  /// No description provided for @settingStoragePermissionOpen.
  ///
  /// In en, this message translates to:
  /// **'Open settings'**
  String get settingStoragePermissionOpen;

  /// No description provided for @commonCancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// Settings screen title for choosing which sources are used during download fallback
  ///
  /// In en, this message translates to:
  /// **'Fallback sources'**
  String get fallbackSourcesTitle;

  /// Explanatory header text on the fallback-sources settings screen
  ///
  /// In en, this message translates to:
  /// **'Unchecked sources are skipped during fallback.'**
  String get fallbackSourcesHeader;

  /// Settings screen title for choosing which extension supplies the Search suggestions feed
  ///
  /// In en, this message translates to:
  /// **'Suggestions source'**
  String get homeFeedSourceTitle;

  /// Settings screen subtitle explaining the suggestions source setting
  ///
  /// In en, this message translates to:
  /// **'Extension that supplies the Search suggestions feed'**
  String get homeFeedSourceSubtitle;

  /// Chooser option: automatically use the first enabled extension that supports suggestions
  ///
  /// In en, this message translates to:
  /// **'Auto (first available)'**
  String get homeFeedSourceAuto;

  /// Chooser option: disable the Search suggestions feed
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get homeFeedSourceOffLabel;

  /// Subtitle on a completed queue item showing which provider delivered the file
  ///
  /// In en, this message translates to:
  /// **'Downloaded via {service}'**
  String queueDownloadedVia(String service);

  /// Subtitle on a completed queue item when the winning provider differs from the originally requested one
  ///
  /// In en, this message translates to:
  /// **'Downloaded via {service} (fallback from {original})'**
  String queueDownloadedViaFallback(String service, String original);

  /// Lyrics viewer screen title
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get lyricsTitle;

  /// Empty state when a track has no lyrics
  ///
  /// In en, this message translates to:
  /// **'No lyrics found for this track.'**
  String get lyricsNotFound;

  /// Shown when the track is instrumental (backend returns [instrumental:true])
  ///
  /// In en, this message translates to:
  /// **'Instrumental track'**
  String get lyricsInstrumental;

  /// Track-detail menu action to open the lyrics viewer
  ///
  /// In en, this message translates to:
  /// **'View lyrics'**
  String get viewLyrics;

  /// Title of the help dialog shown when the verification browser could not be opened automatically
  ///
  /// In en, this message translates to:
  /// **'Verify this source'**
  String get extensionVerificationHelpTitleManual;

  /// Title of the help dialog shown while waiting for the user to finish browser verification
  ///
  /// In en, this message translates to:
  /// **'Waiting for verification'**
  String get extensionVerificationHelpTitleWaiting;

  /// Body of the verification help dialog when the browser could not be launched
  ///
  /// In en, this message translates to:
  /// **'We couldn\'t open the browser automatically. Copy the link below and open it to finish verification, then try downloading again.'**
  String get extensionVerificationHelpMessageManual;

  /// Body of the verification help dialog while waiting for the grant to complete
  ///
  /// In en, this message translates to:
  /// **'Finish the verification in your browser. If it says Verified but doesn\'t return here, tap Copy link on that page and paste it here. If the page didn\'t open, use the link below.'**
  String get extensionVerificationHelpMessageWaiting;

  /// Verification help dialog action that copies the challenge URL
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get extensionVerificationCopyLink;

  /// Verification help dialog action that finishes verification from the return link copied in the browser
  ///
  /// In en, this message translates to:
  /// **'Paste return link'**
  String get extensionVerificationPasteLink;

  /// Shown in the verification help dialog when the clipboard holds something else
  ///
  /// In en, this message translates to:
  /// **'No return link on the clipboard. Tap Copy link on the verification page, then paste again.'**
  String get extensionVerificationNoReturnLink;

  /// Verification help dialog action that retries launching the challenge URL
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get extensionVerificationOpenBrowser;

  /// Verification help dialog dismiss action
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get extensionVerificationClose;

  /// Snackbar confirming the verification link was copied to the clipboard
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get extensionVerificationLinkCopied;

  /// Chip/banner on the Sources screen when installed extensions have newer versions
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 extension update available} other{{count} extension updates available}}'**
  String extensionUpdatesAvailable(int count);

  /// Action to update every extension with an available update
  ///
  /// In en, this message translates to:
  /// **'Update all'**
  String get extensionUpdateAll;

  /// Per-extension update button label
  ///
  /// In en, this message translates to:
  /// **'Update to v{version}'**
  String extensionUpdateTo(String version);

  /// Note shown under an installed extension when a newer version exists
  ///
  /// In en, this message translates to:
  /// **'New version v{version} available'**
  String extensionUpdateNote(String version);

  /// Snackbar while extension updates are being applied
  ///
  /// In en, this message translates to:
  /// **'Updating extensions…'**
  String get extensionUpdating;

  /// Snackbar after extension updates complete
  ///
  /// In en, this message translates to:
  /// **'Extensions updated'**
  String get extensionUpdated;

  /// Snackbar when an extension update fails
  ///
  /// In en, this message translates to:
  /// **'Update failed'**
  String get extensionUpdateFailed;

  /// Tooltip for the in-list preview button when idle or paused
  ///
  /// In en, this message translates to:
  /// **'Play preview'**
  String get previewPlay;

  /// Tooltip for the in-list preview button while playing or loading
  ///
  /// In en, this message translates to:
  /// **'Stop preview'**
  String get previewStop;

  /// Snackbar shown when a track's preview fails to play
  ///
  /// In en, this message translates to:
  /// **'Preview unavailable'**
  String get previewUnavailable;

  /// Onboarding: advance to the next page
  ///
  /// In en, this message translates to:
  /// **'Next'**
  String get onbNext;

  /// Onboarding: skip the optional feature tour
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get onbSkip;

  /// Onboarding: postpone installing a download source
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get onbLater;

  /// Onboarding: finish the flow and enter the app
  ///
  /// In en, this message translates to:
  /// **'Get started'**
  String get onbGetStarted;

  /// Onboarding welcome page subtitle
  ///
  /// In en, this message translates to:
  /// **'Download genuine lossless FLAC, right on your phone.'**
  String get onbWelcomeSubtitle;

  /// Onboarding: title of the combined permissions + folder step
  ///
  /// In en, this message translates to:
  /// **'Get ready to download'**
  String get onbPrepTitle;

  /// Onboarding: description of the prepare step
  ///
  /// In en, this message translates to:
  /// **'Grant access and pick where to save — just once.'**
  String get onbPrepDesc;

  /// Onboarding: storage permission row title
  ///
  /// In en, this message translates to:
  /// **'Storage access'**
  String get onbPermStorage;

  /// Onboarding: storage permission row subtitle
  ///
  /// In en, this message translates to:
  /// **'All files access'**
  String get onbPermStorageDesc;

  /// Onboarding: notification permission row title
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get onbPermNotif;

  /// Onboarding: notification permission row subtitle
  ///
  /// In en, this message translates to:
  /// **'Background download progress'**
  String get onbPermNotifDesc;

  /// Onboarding: download folder row title
  ///
  /// In en, this message translates to:
  /// **'Download folder'**
  String get onbFolder;

  /// Onboarding: button to grant a permission
  ///
  /// In en, this message translates to:
  /// **'Grant'**
  String get onbGrant;

  /// Onboarding: button to enable notifications
  ///
  /// In en, this message translates to:
  /// **'Enable'**
  String get onbEnable;

  /// Onboarding: button to change the download folder
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get onbChange;

  /// Onboarding: button to choose the download folder when none is set
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get onbChoose;

  /// Onboarding: title of the sources step
  ///
  /// In en, this message translates to:
  /// **'Install a download source'**
  String get onbSourcesTitle;

  /// Onboarding: description of the sources step
  ///
  /// In en, this message translates to:
  /// **'Music comes from extensions — there are no built-in sources. Install at least one \'download\' source to get started.'**
  String get onbSourcesDesc;

  /// Onboarding: sources guide step 1
  ///
  /// In en, this message translates to:
  /// **'Open Settings → Sources & Extensions → Discover'**
  String get onbSourcesStep1;

  /// Onboarding: sources guide step 2
  ///
  /// In en, this message translates to:
  /// **'Filter by \'download\' and tap Install on a source'**
  String get onbSourcesStep2;

  /// Onboarding: sources guide step 3
  ///
  /// In en, this message translates to:
  /// **'Enable it; if its dot is amber, verify in the browser'**
  String get onbSourcesStep3;

  /// Onboarding: button that deep-links to the Sources screen
  ///
  /// In en, this message translates to:
  /// **'Open Sources & Extensions'**
  String get onbSourcesOpen;

  /// Onboarding: warning that no download source is installed
  ///
  /// In en, this message translates to:
  /// **'No download source yet — you can\'t download music until you add one.'**
  String get onbSourcesWarn;

  /// Onboarding: title of the spectral verify feature page
  ///
  /// In en, this message translates to:
  /// **'Verify lossless'**
  String get onbVerifyTitle;

  /// Onboarding: description of the verify feature
  ///
  /// In en, this message translates to:
  /// **'Analyze the frequency spectrum to catch fake lossless transcoded from MP3.'**
  String get onbVerifyDesc;

  /// Onboarding: subtitle under the sample lossless verdict
  ///
  /// In en, this message translates to:
  /// **'Spectrum reaches 22 kHz with no cutoff wall'**
  String get onbVerifyVerdictSub;

  /// Onboarding: title of the DLNA cast feature page
  ///
  /// In en, this message translates to:
  /// **'Play on your devices'**
  String get onbCastTitle;

  /// Onboarding: description of the cast feature
  ///
  /// In en, this message translates to:
  /// **'Cast lossless music to a DLNA TV, speaker or amp on the same Wi-Fi.'**
  String get onbCastDesc;

  /// Onboarding: sample cast target — a TV
  ///
  /// In en, this message translates to:
  /// **'Living room TV'**
  String get onbCastExampleTv;

  /// Onboarding: sample cast target — a speaker
  ///
  /// In en, this message translates to:
  /// **'Bedroom speaker'**
  String get onbCastExampleSpeaker;

  /// Onboarding: badge on the active cast target
  ///
  /// In en, this message translates to:
  /// **'PLAYING'**
  String get onbCastPlaying;

  /// Onboarding: closing message on the final page
  ///
  /// In en, this message translates to:
  /// **'All set — enjoy the music!'**
  String get onbReady;

  /// No description provided for @requiresEngine.
  ///
  /// In en, this message translates to:
  /// **'Requires engine {version}'**
  String requiresEngine(String version);

  /// No description provided for @logsTitle.
  ///
  /// In en, this message translates to:
  /// **'Logs'**
  String get logsTitle;

  /// No description provided for @logsAll.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get logsAll;

  /// No description provided for @logsWarnPlus.
  ///
  /// In en, this message translates to:
  /// **'Warn+'**
  String get logsWarnPlus;

  /// No description provided for @logsError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get logsError;

  /// No description provided for @logsCopyAll.
  ///
  /// In en, this message translates to:
  /// **'Copy all'**
  String get logsCopyAll;

  /// No description provided for @logsClear.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get logsClear;

  /// No description provided for @logsCopied.
  ///
  /// In en, this message translates to:
  /// **'Logs copied'**
  String get logsCopied;

  /// No description provided for @logsEmpty.
  ///
  /// In en, this message translates to:
  /// **'No logs yet'**
  String get logsEmpty;

  /// No description provided for @logsAppVersion.
  ///
  /// In en, this message translates to:
  /// **'App {version}'**
  String logsAppVersion(String version);

  /// No description provided for @logsEngineVersion.
  ///
  /// In en, this message translates to:
  /// **'Engine {version}'**
  String logsEngineVersion(String version);

  /// No description provided for @logsVersionUnavailable.
  ///
  /// In en, this message translates to:
  /// **'App version unavailable'**
  String get logsVersionUnavailable;

  /// No description provided for @fileSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Filenames and artist tags'**
  String get fileSettingsTitle;

  /// No description provided for @filenameTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Filename template'**
  String get filenameTemplateTitle;

  /// No description provided for @albumFolderTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Album folder template'**
  String get albumFolderTemplateTitle;

  /// No description provided for @artistTagModeTitle.
  ///
  /// In en, this message translates to:
  /// **'Artist tag mode'**
  String get artistTagModeTitle;

  /// No description provided for @artistTagJoined.
  ///
  /// In en, this message translates to:
  /// **'Joined artists'**
  String get artistTagJoined;

  /// No description provided for @artistTagSplitVorbis.
  ///
  /// In en, this message translates to:
  /// **'Multiple values (Vorbis formats)'**
  String get artistTagSplitVorbis;

  /// No description provided for @artistTagPrimary.
  ///
  /// In en, this message translates to:
  /// **'Primary artist only'**
  String get artistTagPrimary;

  /// No description provided for @artistTagModeDescription.
  ///
  /// In en, this message translates to:
  /// **'Multiple values writes separate artist values in FLAC, Ogg and Opus. Other formats use joined artists. Primary keeps only the first artist.'**
  String get artistTagModeDescription;

  /// No description provided for @metadataSeparatorsDescription.
  ///
  /// In en, this message translates to:
  /// **'Separators for downloaded tags. Empty keeps provider values. Use up to 16 characters without control characters.'**
  String get metadataSeparatorsDescription;

  /// No description provided for @separatorArtist.
  ///
  /// In en, this message translates to:
  /// **'Artist separator'**
  String get separatorArtist;

  /// No description provided for @separatorAlbumArtist.
  ///
  /// In en, this message translates to:
  /// **'Album artist separator'**
  String get separatorAlbumArtist;

  /// No description provided for @separatorComposer.
  ///
  /// In en, this message translates to:
  /// **'Composer separator'**
  String get separatorComposer;

  /// No description provided for @separatorGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre separator'**
  String get separatorGenre;

  /// No description provided for @separatorOriginal.
  ///
  /// In en, this message translates to:
  /// **'Keep provider values'**
  String get separatorOriginal;

  /// No description provided for @separatorError.
  ///
  /// In en, this message translates to:
  /// **'Use at most 16 characters, without control characters.'**
  String get separatorError;

  /// No description provided for @downloadTagsTitle.
  ///
  /// In en, this message translates to:
  /// **'Tags to write'**
  String get downloadTagsTitle;

  /// No description provided for @downloadTagsDescription.
  ///
  /// In en, this message translates to:
  /// **'Turn off a tag to leave it out of new downloads. Files you already have are not changed.'**
  String get downloadTagsDescription;

  /// No description provided for @downloadTagGenre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get downloadTagGenre;

  /// No description provided for @downloadTagComposer.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get downloadTagComposer;

  /// No description provided for @downloadTagComment.
  ///
  /// In en, this message translates to:
  /// **'Comment'**
  String get downloadTagComment;

  /// No description provided for @downloadTagLabel.
  ///
  /// In en, this message translates to:
  /// **'Record label'**
  String get downloadTagLabel;

  /// No description provided for @downloadTagCopyright.
  ///
  /// In en, this message translates to:
  /// **'Copyright'**
  String get downloadTagCopyright;

  /// No description provided for @downloadTagIsrcHint.
  ///
  /// In en, this message translates to:
  /// **'Without it, some duplicates may be downloaded again.'**
  String get downloadTagIsrcHint;

  /// No description provided for @templateDefault.
  ///
  /// In en, this message translates to:
  /// **'Default (current behavior)'**
  String get templateDefault;

  /// No description provided for @templateCustom.
  ///
  /// In en, this message translates to:
  /// **'Custom'**
  String get templateCustom;

  /// No description provided for @templatePlaceholderError.
  ///
  /// In en, this message translates to:
  /// **'Use supported placeholders with matching braces.'**
  String get templatePlaceholderError;

  /// No description provided for @templatePathError.
  ///
  /// In en, this message translates to:
  /// **'Filename: no / or \\. Folders: relative paths only; no empty, . or .. segments.'**
  String get templatePathError;

  /// No description provided for @templateEmptyError.
  ///
  /// In en, this message translates to:
  /// **'Enter a template that produces a non-empty name (up to 1024 characters).'**
  String get templateEmptyError;

  /// No description provided for @templatePlaceholders.
  ///
  /// In en, this message translates to:
  /// **'Supported placeholders:'**
  String get templatePlaceholders;

  /// No description provided for @templatePaddingHelp.
  ///
  /// In en, this message translates to:
  /// **'Numeric padding: {examples} (1–9 digits). Date uses the source release date.'**
  String templatePaddingHelp(String examples);

  /// No description provided for @templateFolderHelp.
  ///
  /// In en, this message translates to:
  /// **'Overrides folder layout. Separate folder levels with /. Metadata cannot add folder levels.'**
  String get templateFolderHelp;

  /// No description provided for @templateDiscSafety.
  ///
  /// In en, this message translates to:
  /// **'For multi-disc albums, custom filenames without a disc placeholder automatically gain a disc- prefix. Tags remain the source for library titles with custom names.'**
  String get templateDiscSafety;

  /// No description provided for @templatePreviewSingle.
  ///
  /// In en, this message translates to:
  /// **'Preview · single disc'**
  String get templatePreviewSingle;

  /// No description provided for @templatePreviewMulti.
  ///
  /// In en, this message translates to:
  /// **'Preview · multiple discs'**
  String get templatePreviewMulti;

  /// No description provided for @queuePause.
  ///
  /// In en, this message translates to:
  /// **'Pause queue'**
  String get queuePause;

  /// No description provided for @queueResume.
  ///
  /// In en, this message translates to:
  /// **'Resume queue'**
  String get queueResume;

  /// No description provided for @queuePaused.
  ///
  /// In en, this message translates to:
  /// **'Paused — current downloads will finish'**
  String get queuePaused;

  /// No description provided for @queueWaitingWifi.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi'**
  String get queueWaitingWifi;

  /// No description provided for @queueClearCompleted.
  ///
  /// In en, this message translates to:
  /// **'Clear completed'**
  String get queueClearCompleted;

  /// No description provided for @queueRetryAllFailed.
  ///
  /// In en, this message translates to:
  /// **'Retry all failed'**
  String get queueRetryAllFailed;

  /// No description provided for @settingSimultaneousDownloads.
  ///
  /// In en, this message translates to:
  /// **'Simultaneous downloads'**
  String get settingSimultaneousDownloads;

  /// No description provided for @settingWifiOnly.
  ///
  /// In en, this message translates to:
  /// **'Download on Wi-Fi only'**
  String get settingWifiOnly;

  /// No description provided for @settingWifiOnlyDescription.
  ///
  /// In en, this message translates to:
  /// **'Wait for an unmetered Wi-Fi connection before starting new downloads.'**
  String get settingWifiOnlyDescription;

  /// No description provided for @lyricsSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get lyricsSettingsTitle;

  /// No description provided for @lyricsSettingsDescription.
  ///
  /// In en, this message translates to:
  /// **'Providers, fetch options and saving'**
  String get lyricsSettingsDescription;

  /// No description provided for @lyricsProviderOrder.
  ///
  /// In en, this message translates to:
  /// **'Provider order'**
  String get lyricsProviderOrder;

  /// No description provided for @lyricsProviderOrderDescription.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. At least one provider must stay enabled.'**
  String get lyricsProviderOrderDescription;

  /// No description provided for @lyricsEngineDefaults.
  ///
  /// In en, this message translates to:
  /// **'Use engine default order'**
  String get lyricsEngineDefaults;

  /// No description provided for @lyricsSaveMode.
  ///
  /// In en, this message translates to:
  /// **'Save lyrics'**
  String get lyricsSaveMode;

  /// No description provided for @lyricsModeEmbed.
  ///
  /// In en, this message translates to:
  /// **'Embed in audio file'**
  String get lyricsModeEmbed;

  /// No description provided for @lyricsModeExternal.
  ///
  /// In en, this message translates to:
  /// **'Save as .lrc file'**
  String get lyricsModeExternal;

  /// No description provided for @lyricsModeBoth.
  ///
  /// In en, this message translates to:
  /// **'Embed and save .lrc'**
  String get lyricsModeBoth;

  /// No description provided for @lyricsModeOff.
  ///
  /// In en, this message translates to:
  /// **'Do not save'**
  String get lyricsModeOff;

  /// No description provided for @lyricsTranslation.
  ///
  /// In en, this message translates to:
  /// **'NetEase translation'**
  String get lyricsTranslation;

  /// No description provided for @lyricsRomanization.
  ///
  /// In en, this message translates to:
  /// **'NetEase romanization'**
  String get lyricsRomanization;

  /// No description provided for @lyricsMultiPerson.
  ///
  /// In en, this message translates to:
  /// **'Separate singers in word-synced lyrics'**
  String get lyricsMultiPerson;

  /// No description provided for @lyricsPreferBestTiming.
  ///
  /// In en, this message translates to:
  /// **'Prefer best-timed lyrics'**
  String get lyricsPreferBestTiming;

  /// No description provided for @lyricsPreferBestTimingSubtitle.
  ///
  /// In en, this message translates to:
  /// **'When off, use the first lyrics found in provider order.'**
  String get lyricsPreferBestTimingSubtitle;

  /// No description provided for @lyricsAppleWordSync.
  ///
  /// In en, this message translates to:
  /// **'Apple Music word synchronization (ELRC)'**
  String get lyricsAppleWordSync;

  /// No description provided for @lyricsMusixmatchLanguage.
  ///
  /// In en, this message translates to:
  /// **'Musixmatch language'**
  String get lyricsMusixmatchLanguage;

  /// No description provided for @lyricsLanguageHint.
  ///
  /// In en, this message translates to:
  /// **'Language code (e.g. vi, en); empty for automatic'**
  String get lyricsLanguageHint;

  /// No description provided for @lyricsSettingsError.
  ///
  /// In en, this message translates to:
  /// **'Could not apply lyrics settings. Please try again.'**
  String get lyricsSettingsError;

  /// No description provided for @downloadHistory.
  ///
  /// In en, this message translates to:
  /// **'Download history'**
  String get downloadHistory;

  /// No description provided for @historyEmpty.
  ///
  /// In en, this message translates to:
  /// **'No download history'**
  String get historyEmpty;

  /// No description provided for @historySearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search title or artist'**
  String get historySearchHint;

  /// No description provided for @historyRemove.
  ///
  /// In en, this message translates to:
  /// **'Remove entry'**
  String get historyRemove;

  /// No description provided for @historyOpenLocation.
  ///
  /// In en, this message translates to:
  /// **'Open file location'**
  String get historyOpenLocation;

  /// No description provided for @historyLocationUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Could not open the file location'**
  String get historyLocationUnavailable;

  /// No description provided for @historyError.
  ///
  /// In en, this message translates to:
  /// **'Could not load download history'**
  String get historyError;

  /// No description provided for @historyDownloaded.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get historyDownloaded;

  /// No description provided for @historyNext.
  ///
  /// In en, this message translates to:
  /// **'Next page'**
  String get historyNext;

  /// No description provided for @historyPrevious.
  ///
  /// In en, this message translates to:
  /// **'Previous page'**
  String get historyPrevious;

  /// No description provided for @batchRefreshMetadata.
  ///
  /// In en, this message translates to:
  /// **'Refresh metadata'**
  String get batchRefreshMetadata;

  /// No description provided for @batchRefreshAlbum.
  ///
  /// In en, this message translates to:
  /// **'Refresh album'**
  String get batchRefreshAlbum;

  /// No description provided for @librarySelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get librarySelectAll;

  /// No description provided for @librarySelectAlbum.
  ///
  /// In en, this message translates to:
  /// **'Select album'**
  String get librarySelectAlbum;

  /// No description provided for @batchRefreshCancelled.
  ///
  /// In en, this message translates to:
  /// **'Refresh cancelled'**
  String get batchRefreshCancelled;

  /// No description provided for @batchRefreshCancelling.
  ///
  /// In en, this message translates to:
  /// **'Finishing current file…'**
  String get batchRefreshCancelling;

  /// No description provided for @batchRefreshDismiss.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get batchRefreshDismiss;

  /// No description provided for @batchRefreshErrors.
  ///
  /// In en, this message translates to:
  /// **'View failures'**
  String get batchRefreshErrors;

  /// No description provided for @librarySelectedCount.
  ///
  /// In en, this message translates to:
  /// **'{count} selected'**
  String librarySelectedCount(int count);

  /// No description provided for @batchRefreshProgress.
  ///
  /// In en, this message translates to:
  /// **'Refreshing {completed}/{total}'**
  String batchRefreshProgress(int completed, int total);

  /// No description provided for @batchRefreshSummary.
  ///
  /// In en, this message translates to:
  /// **'{success}/{total} refreshed · {failed} failed'**
  String batchRefreshSummary(int success, int total, int failed);

  /// No description provided for @reorganizeTitle.
  ///
  /// In en, this message translates to:
  /// **'Reorganize downloaded files'**
  String get reorganizeTitle;

  /// No description provided for @reorganizeExisting.
  ///
  /// In en, this message translates to:
  /// **'Apply to existing files…'**
  String get reorganizeExisting;

  /// No description provided for @reorganizeApply.
  ///
  /// In en, this message translates to:
  /// **'Apply changes'**
  String get reorganizeApply;

  /// No description provided for @reorganizeMoved.
  ///
  /// In en, this message translates to:
  /// **'Moved'**
  String get reorganizeMoved;

  /// No description provided for @reorganizeSkipped.
  ///
  /// In en, this message translates to:
  /// **'Skipped'**
  String get reorganizeSkipped;

  /// No description provided for @reorganizeFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed: {error}'**
  String reorganizeFailed(String error);

  /// No description provided for @reorganizeReady.
  ///
  /// In en, this message translates to:
  /// **'Will move'**
  String get reorganizeReady;

  /// No description provided for @reorganizeUnchanged.
  ///
  /// In en, this message translates to:
  /// **'Unchanged'**
  String get reorganizeUnchanged;

  /// No description provided for @reorganizeConflict.
  ///
  /// In en, this message translates to:
  /// **'Conflict — skipped'**
  String get reorganizeConflict;

  /// No description provided for @reorganizeMissing.
  ///
  /// In en, this message translates to:
  /// **'File missing — skipped'**
  String get reorganizeMissing;

  /// No description provided for @reorganizeUnsafe.
  ///
  /// In en, this message translates to:
  /// **'Outside download root or unsafe path — skipped'**
  String get reorganizeUnsafe;

  /// No description provided for @reorganizeBusy.
  ///
  /// In en, this message translates to:
  /// **'Wait for downloads and file updates to finish, then try again.'**
  String get reorganizeBusy;

  /// No description provided for @libraryBusyHint.
  ///
  /// In en, this message translates to:
  /// **'Library busy. Wait for downloads or file updates to finish.'**
  String get libraryBusyHint;

  /// No description provided for @reorganizeCancelled.
  ///
  /// In en, this message translates to:
  /// **'Cancelled. Completed moves are kept.'**
  String get reorganizeCancelled;

  /// No description provided for @reorganizePreview.
  ///
  /// In en, this message translates to:
  /// **'{ready} to move · {unchanged} unchanged · {conflicts} conflicts. Review paths before applying. Only downloaded history files are included.'**
  String reorganizePreview(int ready, int unchanged, int conflicts);

  /// No description provided for @reorganizeProgress.
  ///
  /// In en, this message translates to:
  /// **'Moving {done}/{total}'**
  String reorganizeProgress(int done, int total);

  /// No description provided for @reorganizeSummary.
  ///
  /// In en, this message translates to:
  /// **'{moved} moved · {skipped} skipped'**
  String reorganizeSummary(int moved, int skipped);

  /// No description provided for @reorganizeError.
  ///
  /// In en, this message translates to:
  /// **'Could not reorganize files: {error}'**
  String reorganizeError(String error);

  /// No description provided for @downloadRedownloadFakeHiRes.
  ///
  /// In en, this message translates to:
  /// **'Re-download fake Hi-Res'**
  String get downloadRedownloadFakeHiRes;

  /// No description provided for @downloadRedownloadFakeHiResSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Off by default. Check Hi-Res downloads and replace only when every audio sample is preserved. Keep the original if verification or processing fails'**
  String get downloadRedownloadFakeHiResSubtitle;

  /// No description provided for @queueReplacedFakeHiRes.
  ///
  /// In en, this message translates to:
  /// **'Replaced fake Hi-Res with CD quality'**
  String get queueReplacedFakeHiRes;

  /// No description provided for @downloadAutoConvert.
  ///
  /// In en, this message translates to:
  /// **'Auto-convert downloads'**
  String get downloadAutoConvert;

  /// No description provided for @downloadAutoConvertSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Convert lossless downloads after verification. Caps only reduce resolution. Lossy formats and ALAC replace the original FLAC file.'**
  String get downloadAutoConvertSubtitle;

  /// No description provided for @downloadAutoConvertFormat.
  ///
  /// In en, this message translates to:
  /// **'Output format'**
  String get downloadAutoConvertFormat;

  /// No description provided for @downloadAutoConvertMaxBitDepth.
  ///
  /// In en, this message translates to:
  /// **'Maximum bit depth'**
  String get downloadAutoConvertMaxBitDepth;

  /// No description provided for @downloadAutoConvertMaxSampleRate.
  ///
  /// In en, this message translates to:
  /// **'Maximum sample rate'**
  String get downloadAutoConvertMaxSampleRate;

  /// No description provided for @downloadAutoConvertKeepOriginal.
  ///
  /// In en, this message translates to:
  /// **'Keep original'**
  String get downloadAutoConvertKeepOriginal;

  /// No description provided for @downloadAutoConvertBitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get downloadAutoConvertBitrate;

  /// No description provided for @extSettingsTitle.
  ///
  /// In en, this message translates to:
  /// **'Extension settings'**
  String get extSettingsTitle;

  /// No description provided for @extSettingsLoadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not load extension settings'**
  String get extSettingsLoadFailed;

  /// No description provided for @extSettingsSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save extension settings'**
  String get extSettingsSaveFailed;

  /// No description provided for @extSettingNotSet.
  ///
  /// In en, this message translates to:
  /// **'Not set'**
  String get extSettingNotSet;

  /// No description provided for @extSettingRequiredEmpty.
  ///
  /// In en, this message translates to:
  /// **'Required value is empty'**
  String get extSettingRequiredEmpty;

  /// No description provided for @extSettingInvalidNumber.
  ///
  /// In en, this message translates to:
  /// **'Enter a valid number'**
  String get extSettingInvalidNumber;

  /// No description provided for @extActionFailed.
  ///
  /// In en, this message translates to:
  /// **'Extension action failed'**
  String get extActionFailed;

  /// No description provided for @extAuthOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open sign-in URL'**
  String get extAuthOpenFailed;

  /// No description provided for @audioAnalysisSaveSpectrogram.
  ///
  /// In en, this message translates to:
  /// **'Save Spectrogram'**
  String get audioAnalysisSaveSpectrogram;

  /// No description provided for @audioAnalysisSpectrogramSaved.
  ///
  /// In en, this message translates to:
  /// **'Spectrogram saved to {fileName}'**
  String audioAnalysisSpectrogramSaved(String fileName);

  /// No description provided for @audioAnalysisSpectrogramSaveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not save spectrogram'**
  String get audioAnalysisSpectrogramSaveFailed;

  /// No description provided for @useAlbumArtistForFoldersTitle.
  ///
  /// In en, this message translates to:
  /// **'Use album artist for folders'**
  String get useAlbumArtistForFoldersTitle;

  /// No description provided for @usePrimaryArtistOnlyTitle.
  ///
  /// In en, this message translates to:
  /// **'Use primary artist only'**
  String get usePrimaryArtistOnlyTitle;

  /// No description provided for @filterContributingArtistsInAlbumArtistTitle.
  ///
  /// In en, this message translates to:
  /// **'Filter contributing album artists'**
  String get filterContributingArtistsInAlbumArtistTitle;

  /// No description provided for @filterContributingArtistsInAlbumArtistHelp.
  ///
  /// In en, this message translates to:
  /// **'Keep only the primary album artist in folders and metadata.'**
  String get filterContributingArtistsInAlbumArtistHelp;

  /// No description provided for @separateSinglesTitle.
  ///
  /// In en, this message translates to:
  /// **'Separate singles'**
  String get separateSinglesTitle;

  /// No description provided for @albumFolderStructureTitle.
  ///
  /// In en, this message translates to:
  /// **'Album folder structure'**
  String get albumFolderStructureTitle;

  /// No description provided for @albumFolderArtistAlbum.
  ///
  /// In en, this message translates to:
  /// **'Albums / Artist / Album; Singles'**
  String get albumFolderArtistAlbum;

  /// No description provided for @albumFolderArtistYearAlbum.
  ///
  /// In en, this message translates to:
  /// **'Albums / Artist / [Year] Album; Singles'**
  String get albumFolderArtistYearAlbum;

  /// No description provided for @albumFolderAlbumOnly.
  ///
  /// In en, this message translates to:
  /// **'Albums / Album; Singles'**
  String get albumFolderAlbumOnly;

  /// No description provided for @albumFolderYearAlbum.
  ///
  /// In en, this message translates to:
  /// **'Albums / [Year] Album; Singles'**
  String get albumFolderYearAlbum;

  /// No description provided for @albumFolderArtistAlbumSingles.
  ///
  /// In en, this message translates to:
  /// **'Artist / Album; Artist / Singles'**
  String get albumFolderArtistAlbumSingles;

  /// No description provided for @albumFolderArtistAlbumFlat.
  ///
  /// In en, this message translates to:
  /// **'Artist / Album; singles in Artist'**
  String get albumFolderArtistAlbumFlat;

  /// No description provided for @singleFilenameTemplateTitle.
  ///
  /// In en, this message translates to:
  /// **'Single filename template'**
  String get singleFilenameTemplateTitle;

  /// No description provided for @folderRulesSinglePreview.
  ///
  /// In en, this message translates to:
  /// **'Single release preview'**
  String get folderRulesSinglePreview;

  /// No description provided for @createPlaylistFolderTitle.
  ///
  /// In en, this message translates to:
  /// **'Create playlist folder'**
  String get createPlaylistFolderTitle;

  /// No description provided for @folderLayoutPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get folderLayoutPlaylist;

  /// No description provided for @exportM3u8.
  ///
  /// In en, this message translates to:
  /// **'Export M3U8'**
  String get exportM3u8;

  /// No description provided for @playlistExportDone.
  ///
  /// In en, this message translates to:
  /// **'Exported {count} of {total} tracks'**
  String playlistExportDone(int count, int total);

  /// No description provided for @playlistExportFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not export M3U8'**
  String get playlistExportFailed;

  /// No description provided for @copyServiceLink.
  ///
  /// In en, this message translates to:
  /// **'Copy {service} link'**
  String copyServiceLink(String service);

  /// No description provided for @copiedServiceLink.
  ///
  /// In en, this message translates to:
  /// **'Copied {service} link'**
  String copiedServiceLink(String service);

  /// No description provided for @historyFindMoved.
  ///
  /// In en, this message translates to:
  /// **'Find moved downloads'**
  String get historyFindMoved;

  /// No description provided for @historyFindMovedDescription.
  ///
  /// In en, this message translates to:
  /// **'Find files moved with the download folder. Folder layout and filenames must be unchanged.'**
  String get historyFindMovedDescription;

  /// No description provided for @historyFindMovedResult.
  ///
  /// In en, this message translates to:
  /// **'Relinked {relinked}; still missing: {missing}.'**
  String historyFindMovedResult(int relinked, int missing);

  /// No description provided for @librarySort.
  ///
  /// In en, this message translates to:
  /// **'Sort library'**
  String get librarySort;

  /// No description provided for @librarySortTitle.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get librarySortTitle;

  /// No description provided for @librarySortSizeDesc.
  ///
  /// In en, this message translates to:
  /// **'File size (largest first)'**
  String get librarySortSizeDesc;

  /// No description provided for @librarySortSizeAsc.
  ///
  /// In en, this message translates to:
  /// **'File size (smallest first)'**
  String get librarySortSizeAsc;

  /// No description provided for @libraryScanFailureCount.
  ///
  /// In en, this message translates to:
  /// **'{count} files could not be read'**
  String libraryScanFailureCount(int count);

  /// No description provided for @queueEmptyTitle.
  ///
  /// In en, this message translates to:
  /// **'Nothing downloading yet'**
  String get queueEmptyTitle;

  /// No description provided for @queueEmptyBody.
  ///
  /// In en, this message translates to:
  /// **'Search for a song or album, or paste a link. Every download is spectrum-checked.'**
  String get queueEmptyBody;

  /// No description provided for @queueEmptyAction.
  ///
  /// In en, this message translates to:
  /// **'Search songs'**
  String get queueEmptyAction;

  /// No description provided for @settingsGroupSources.
  ///
  /// In en, this message translates to:
  /// **'Sources'**
  String get settingsGroupSources;

  /// No description provided for @settingsGroupDownloads.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get settingsGroupDownloads;

  /// No description provided for @settingsGroupQuality.
  ///
  /// In en, this message translates to:
  /// **'Quality & verification'**
  String get settingsGroupQuality;

  /// No description provided for @settingsGroupApp.
  ///
  /// In en, this message translates to:
  /// **'Application'**
  String get settingsGroupApp;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// No description provided for @aboutLicenses.
  ///
  /// In en, this message translates to:
  /// **'Licenses'**
  String get aboutLicenses;

  /// No description provided for @aboutGitHub.
  ///
  /// In en, this message translates to:
  /// **'GitHub'**
  String get aboutGitHub;

  /// No description provided for @linkOpenFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not open link'**
  String get linkOpenFailed;

  /// No description provided for @sourcesCompact.
  ///
  /// In en, this message translates to:
  /// **'sources'**
  String get sourcesCompact;

  /// No description provided for @serverConnectFrom.
  ///
  /// In en, this message translates to:
  /// **'CONNECT FROM'**
  String get serverConnectFrom;

  /// No description provided for @serverHelpDlna.
  ///
  /// In en, this message translates to:
  /// **'TVs and speakers connect via DLNA.'**
  String get serverHelpDlna;

  /// No description provided for @verdictCutoff.
  ///
  /// In en, this message translates to:
  /// **'Cutoff {value}'**
  String verdictCutoff(String value);

  /// No description provided for @archiveQualityHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get archiveQualityHigh;

  /// No description provided for @archiveQualityLight.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get archiveQualityLight;

  /// No description provided for @archiveStreamOnly.
  ///
  /// In en, this message translates to:
  /// **'Archive.org lets you play this song but not download it'**
  String get archiveStreamOnly;

  /// No description provided for @importTitle.
  ///
  /// In en, this message translates to:
  /// **'Import from link'**
  String get importTitle;

  /// No description provided for @importHint.
  ///
  /// In en, this message translates to:
  /// **'Link or 1234-5678 code'**
  String get importHint;

  /// No description provided for @importPaste.
  ///
  /// In en, this message translates to:
  /// **'Paste and open'**
  String get importPaste;

  /// No description provided for @importHelp.
  ///
  /// In en, this message translates to:
  /// **'Paste a Google Drive, transfer.it or Archive.org link, or a Downcode code. Songs inside a .zip or .rar are listed without downloading the whole file.'**
  String get importHelp;

  /// No description provided for @importLoading.
  ///
  /// In en, this message translates to:
  /// **'Reading the song list...'**
  String get importLoading;

  /// No description provided for @importDownloadAll.
  ///
  /// In en, this message translates to:
  /// **'Download all'**
  String get importDownloadAll;

  /// No description provided for @importDownloadAlbum.
  ///
  /// In en, this message translates to:
  /// **'Download album'**
  String get importDownloadAlbum;

  /// No description provided for @importAlbumCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 album} other{{count} albums}}'**
  String importAlbumCount(int count);

  /// No description provided for @importAlbumReading.
  ///
  /// In en, this message translates to:
  /// **'Reading the song list...'**
  String get importAlbumReading;

  /// No description provided for @importAlbumRetry.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get importAlbumRetry;

  /// No description provided for @importAlbumsFailed.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 album could not be read} other{{count} albums could not be read}}'**
  String importAlbumsFailed(int count);

  /// No description provided for @importSelectAll.
  ///
  /// In en, this message translates to:
  /// **'Select all'**
  String get importSelectAll;

  /// No description provided for @importErrorGeneric.
  ///
  /// In en, this message translates to:
  /// **'Could not open this link'**
  String get importErrorGeneric;

  /// No description provided for @importErrorNetwork.
  ///
  /// In en, this message translates to:
  /// **'Connection problem. Try again.'**
  String get importErrorNetwork;

  /// No description provided for @importErrorNotFound.
  ///
  /// In en, this message translates to:
  /// **'This link or code does not exist or was removed.'**
  String get importErrorNotFound;

  /// No description provided for @importErrorPrivate.
  ///
  /// In en, this message translates to:
  /// **'This link is not public. Ask the owner to share it with anyone who has the link.'**
  String get importErrorPrivate;

  /// No description provided for @importErrorQuota.
  ///
  /// In en, this message translates to:
  /// **'This file reached its download limit. Try again later.'**
  String get importErrorQuota;

  /// No description provided for @importErrorExpired.
  ///
  /// In en, this message translates to:
  /// **'This link has expired.'**
  String get importErrorExpired;

  /// No description provided for @importErrorPassword.
  ///
  /// In en, this message translates to:
  /// **'Links with a password are not supported.'**
  String get importErrorPassword;

  /// No description provided for @importErrorLocked.
  ///
  /// In en, this message translates to:
  /// **'A password is needed to open this.'**
  String get importErrorLocked;

  /// No description provided for @importErrorWrongPassword.
  ///
  /// In en, this message translates to:
  /// **'Wrong password.'**
  String get importErrorWrongPassword;

  /// No description provided for @importEnterPassword.
  ///
  /// In en, this message translates to:
  /// **'Enter password'**
  String get importEnterPassword;

  /// No description provided for @importPasswordHint.
  ///
  /// In en, this message translates to:
  /// **'Archive password'**
  String get importPasswordHint;

  /// No description provided for @importPasswordNote.
  ///
  /// In en, this message translates to:
  /// **'A correct password is also tried on the other albums.'**
  String get importPasswordNote;

  /// No description provided for @importUnlock.
  ///
  /// In en, this message translates to:
  /// **'Open'**
  String get importUnlock;

  /// No description provided for @importErrorUnsupported.
  ///
  /// In en, this message translates to:
  /// **'This link or file type is not supported.'**
  String get importErrorUnsupported;

  /// No description provided for @importErrorCorrupt.
  ///
  /// In en, this message translates to:
  /// **'The file is damaged or incomplete.'**
  String get importErrorCorrupt;

  /// No description provided for @importErrorStorage.
  ///
  /// In en, this message translates to:
  /// **'Not enough free space to download and unpack this album.'**
  String get importErrorStorage;

  /// No description provided for @importErrorEmpty.
  ///
  /// In en, this message translates to:
  /// **'No songs found here.'**
  String get importErrorEmpty;

  /// No description provided for @importErrorNeedsArchive.
  ///
  /// In en, this message translates to:
  /// **'Install the Archive.org source in Settings to open this link.'**
  String get importErrorNeedsArchive;

  /// No description provided for @importSongCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}}'**
  String importSongCount(int count);

  /// No description provided for @importSkipped.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 item could not be read} other{{count} items could not be read}}'**
  String importSkipped(int count);

  /// No description provided for @whatsNewTitle.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get whatsNewTitle;

  /// No description provided for @whatsNewDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get whatsNewDone;

  /// No description provided for @whatsNewImportTitle.
  ///
  /// In en, this message translates to:
  /// **'Import music from a link'**
  String get whatsNewImportTitle;

  /// No description provided for @whatsNewImportBody.
  ///
  /// In en, this message translates to:
  /// **'Paste a Google Drive, transfer.it or Downcode link to download its songs.'**
  String get whatsNewImportBody;

  /// No description provided for @whatsNewTagsTitle.
  ///
  /// In en, this message translates to:
  /// **'Choose tags for downloads'**
  String get whatsNewTagsTitle;

  /// No description provided for @whatsNewTagsBody.
  ///
  /// In en, this message translates to:
  /// **'Decide what information is written to your music files.'**
  String get whatsNewTagsBody;

  /// No description provided for @whatsNewLookTitle.
  ///
  /// In en, this message translates to:
  /// **'A new look'**
  String get whatsNewLookTitle;

  /// No description provided for @whatsNewLookBody.
  ///
  /// In en, this message translates to:
  /// **'Large cover art on Search, albums, artists and the queue.'**
  String get whatsNewLookBody;

  /// No description provided for @whatsNewCancelTitle.
  ///
  /// In en, this message translates to:
  /// **'Cleaner cancelling'**
  String get whatsNewCancelTitle;

  /// No description provided for @whatsNewCancelBody.
  ///
  /// In en, this message translates to:
  /// **'Cancel a song and it stops at once, ready to download again.'**
  String get whatsNewCancelBody;

  /// No description provided for @whatsNewSourcesTitle.
  ///
  /// In en, this message translates to:
  /// **'Works with the latest sources'**
  String get whatsNewSourcesTitle;

  /// No description provided for @whatsNewSourcesBody.
  ///
  /// In en, this message translates to:
  /// **'Open Settings › Sources & Extensions to update the ones you use.'**
  String get whatsNewSourcesBody;

  /// No description provided for @whatsNewAlbumsTitle.
  ///
  /// In en, this message translates to:
  /// **'Download whole albums from links'**
  String get whatsNewAlbumsTitle;

  /// No description provided for @whatsNewAlbumsBody.
  ///
  /// In en, this message translates to:
  /// **'Password-protected archives work too.'**
  String get whatsNewAlbumsBody;

  /// No description provided for @whatsNewFixes.
  ///
  /// In en, this message translates to:
  /// **'Bug fixes and better stability.'**
  String get whatsNewFixes;

  /// No description provided for @trackRedownload.
  ///
  /// In en, this message translates to:
  /// **'Download again'**
  String get trackRedownload;

  /// No description provided for @albumMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min'**
  String albumMinutes(int count);

  /// No description provided for @libraryCountSize.
  ///
  /// In en, this message translates to:
  /// **'{count} tracks · {size}'**
  String libraryCountSize(int count, String size);

  /// No description provided for @feedOpenAlbum.
  ///
  /// In en, this message translates to:
  /// **'Open album'**
  String get feedOpenAlbum;

  /// No description provided for @feedOpenArtist.
  ///
  /// In en, this message translates to:
  /// **'Open artist'**
  String get feedOpenArtist;

  /// No description provided for @feedOpenPlaylist.
  ///
  /// In en, this message translates to:
  /// **'Open playlist'**
  String get feedOpenPlaylist;

  /// No description provided for @loading.
  ///
  /// In en, this message translates to:
  /// **'Loading'**
  String get loading;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'vi'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'vi':
      return AppLocalizationsVi();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
