import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';
import '../models/download_progress.dart';
import '../models/download_request.dart';
import '../models/download_tags.dart';
import '../models/installed_extension.dart';
import '../models/track.dart';
import '../services/app_log.dart';
import '../services/backend_bridge.dart';
import '../services/container_remux_service.dart';
import '../services/download_cover_resolver.dart';
import '../services/download_templates.dart';
import '../services/download_paths.dart';
import '../services/ffmpeg_metadata_service.dart';
import '../services/folder_cover_writer.dart';
import '../services/native_download_worker.dart';
import '../services/history_database.dart';
import '../util/queue_view.dart';
import '../utils/cover_reference.dart';
import '../utils/extension_auth_launcher.dart';
import '../widgets/track_tile.dart'; // TrackDownloadState
import 'download_dir_provider.dart';
import 'download_history_provider.dart';
import 'download_labels_provider.dart';
import 'download_options_provider.dart';
import 'downloads_provider.dart';
import 'extensions_provider.dart';
import 'library_provider.dart';
import 'locale_provider.dart';

// Sentinel used to short-circuit _processQueue when a duplicate is detected,
// allowing the finally block (_isProcessing = false) to still run.
class _DuplicateSkipped implements Exception {}

// ---------------------------------------------------------------------------
// DownloadEntry — persistent client-side queue item
// ---------------------------------------------------------------------------

class DownloadEntry {
  final Track track;
  final String itemId;
  final String status;
  final double progress;
  final int bytesReceived;
  final int? totalBytes;
  final double? speedBytesPerSec;
  final Duration? eta;

  /// Failure reason from the backend (shown on a failed item). Null otherwise.
  final String? error;
  final String? errorType;
  final int? providersTried;

  /// Download intent — preserved so retry can re-enqueue with the same params.
  final String? service;
  final String? quality;
  final String? playlistName;

  /// Extension that raised a verification_required error, as reported by the
  /// backend result's `service` field. May differ from [service] when the
  /// error came from a fallback provider (e.g. qobuz-web behind amazon).
  final String? verificationService;

  /// The provider that actually delivered the file (from the backend result's
  /// `service`). Differs from [service] when a fallback provider won.
  final String? resolvedService;

  final String? filePath;
  final bool alreadyInLibrary;
  final bool replacedFakeHiRes;
  final bool bypassDuplicateCheck;

  const DownloadEntry({
    required this.track,
    required this.itemId,
    required this.status,
    required this.progress,
    required this.bytesReceived,
    this.totalBytes,
    this.speedBytesPerSec,
    this.eta,
    this.error,
    this.errorType,
    this.providersTried,
    this.service,
    this.quality,
    this.playlistName,
    this.verificationService,
    this.resolvedService,
    this.filePath,
    this.alreadyInLibrary = false,
    this.replacedFakeHiRes = false,
    this.bypassDuplicateCheck = false,
  });

  factory DownloadEntry._fromFailedJson(Map<String, dynamic> json) =>
      DownloadEntry(
        track: Track.fromJson(json['track'] as Map<String, dynamic>),
        itemId: json['item_id'] as String,
        // Older versions saved a cancelled download as a failure.
        status: _wasCancelled(json['error_type'] as String?) ? 'cancelled' : 'failed',
        progress: 0,
        bytesReceived: 0,
        service: json['service'] as String?,
        quality: json['quality'] as String?,
        playlistName: json['playlist_name'] as String?,
        error: json['error'] as String?,
        errorType: json['error_type'] as String?,
        providersTried: json['providers_tried'] as int?,
        verificationService: json['verification_service'] as String?,
        bypassDuplicateCheck: json['bypass_duplicate_check'] == true,
      );

  Map<String, dynamic> _failedJson() => {
    'track': track.toJson(),
    'item_id': itemId,
    'service': service,
    'quality': quality,
    'playlist_name': playlistName,
    'error': error,
    'error_type': errorType,
    'providers_tried': providersTried,
    'verification_service': verificationService,
    'bypass_duplicate_check': bypassDuplicateCheck,
  };

  DownloadEntry copyWith({
    String? status,
    double? progress,
    int? bytesReceived,
    int? totalBytes,
    double? speedBytesPerSec,
    Duration? eta,
    String? error,
    String? errorType,
    int? providersTried,
    String? verificationService,
    String? resolvedService,
    String? filePath,
    bool? alreadyInLibrary,
    bool? replacedFakeHiRes,
  }) {
    return DownloadEntry(
      track: track,
      itemId: itemId,
      status: status ?? this.status,
      progress: progress ?? this.progress,
      bytesReceived: bytesReceived ?? this.bytesReceived,
      totalBytes: totalBytes ?? this.totalBytes,
      speedBytesPerSec: speedBytesPerSec ?? this.speedBytesPerSec,
      eta: eta ?? this.eta,
      error: alreadyInLibrary == true ? null : error ?? this.error,
      errorType: (status == 'queued' || status == 'done' || status == 'cancelled') ? null : errorType ?? this.errorType,
      providersTried: (status == 'queued' || status == 'done') ? null : providersTried ?? this.providersTried,
      service: service,
      quality: quality,
      playlistName: playlistName,
      verificationService: verificationService ?? this.verificationService,
      resolvedService: resolvedService ?? this.resolvedService,
      filePath: filePath ?? this.filePath,
      alreadyInLibrary: alreadyInLibrary ?? this.alreadyInLibrary,
      replacedFakeHiRes: replacedFakeHiRes ?? this.replacedFakeHiRes,
      bypassDuplicateCheck: bypassDuplicateCheck,
    );
  }

  /// Nothing more happens to this row unless the user asks for it.
  bool get isFinished =>
      status == 'done' || status == 'failed' || status == 'cancelled';
}

/// Whether the engine or the import downloader stopped because it was told to.
/// They report that as a failure; the queue does not.
bool _wasCancelled(String? errorType) => errorType == 'cancelled';

// ---------------------------------------------------------------------------
// DownloadQueueController — client-side persistent download queue
// ---------------------------------------------------------------------------

final nativeQueueLabelsProvider = Provider<Map<String, String>>((ref) {
  final locale = ref.watch(localeProvider);
  final t = lookupAppLocalizations(locale);
  return {'paused_label': t.queuePaused, 'waiting_wifi_label': t.queueWaitingWifi,
    'pause_label': t.queuePause, 'resume_label': t.queueResume};
});

class QueuePauseReasonNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? value) => state = value;
}

final queuePauseReasonProvider = NotifierProvider<QueuePauseReasonNotifier, String?>(
  QueuePauseReasonNotifier.new,
);

/// Only offer a duplicate override when the current target moves the file.
final canDownloadAnywayProvider = FutureProvider.autoDispose.family<bool, String>((
  ref,
  itemId,
) async {
  final entry = ref.watch(downloadQueueProvider.select(
    (entries) => entries.where((e) => e.itemId == itemId).firstOrNull,
  ));
  if (entry == null ||
      !entry.alreadyInLibrary ||
      // A link names one exact file, and it is already here.
      entry.track.importSource != null ||
      entry.filePath == null ||
      entry.filePath!.isEmpty) {
    return false;
  }
  final directory = ref.watch(downloadDirProvider.future);
  ref.watch(folderOrganizationProvider);
  ref.watch(folderRulesProvider);
  ref.watch(filenameTemplateProvider);
  ref.watch(albumFolderTemplateProvider);
  await Future.wait([
    ref.read(folderOrganizationProvider.notifier).ready,
    ref.read(folderRulesReadyProvider.future),
    ref.read(filenameTemplateProvider.notifier).ready,
    ref.read(albumFolderTemplateProvider.notifier).ready,
  ]);
  final dir = await directory;
  if (!ref.mounted) return false;
  final target = ref
      .read(downloadQueueProvider.notifier)
      ._resolveOutputTarget(dir, entry.track, quality: entry.quality, playlistName: entry.playlistName);
  // DownloadRequest leaves output_ext unset: the engine's destination defaults
  // to .flac. A provider may report a different container after downloading.
  final basename = DownloadTemplates.preview(
    target.template,
    entry.track,
    quality: entry.quality,
  );
  final path = '${target.dir}/$basename.flac';
  return File(entry.filePath!).absolute.uri.normalizePath() !=
      File(path).absolute.uri.normalizePath();
});

class DownloadQueueController extends Notifier<List<DownloadEntry>> {
  static const _failedDownloadsKey = 'failed_download_queue';
  SharedPreferences? _failedPreferences;
  List<String> _savedFailures = const [];
  Future<void> _failedWrite = Future.value();

  final _coverResolver = DownloadCoverResolver();
  final Map<String, Sample> _samples = {};
  final Map<String, Set<String>> _loggedLifecycleEvents = {};

  // One batch at a time; native execution owns per-item concurrency.
  bool _isProcessing = false;
  bool _nativeRunStopped = false;
  bool _manualPaused = false;
  bool? _pendingPause;
  NativeDownloadWorker? _activeWorker;

  Future<void> pause() async {
    _manualPaused = true;
    _pendingPause = true;
    ref.read(queuePauseReasonProvider.notifier).set('paused');
    await _activeWorker?.pause();
  }

  Future<void> resume() async {
    _manualPaused = false;
    _pendingPause = false;
    ref.read(queuePauseReasonProvider.notifier).set(null);
    await _activeWorker?.resume();
    if (ref.mounted) unawaited(_processQueue());
  }

  void clearCompleted() {
    for (final entry in state.where((e) => e.status == 'done').toList()) {
      _removeLocal(entry.itemId);
    }
  }

  void retryAllFailed() {
    for (final entry in state.where((e) => e.status == 'failed').toList()) {
      retry(entry.itemId);
    }
  }

  /// Still in the queue, and neither finished nor cancelled.
  bool _isLive(String itemId) =>
      state.any((e) => e.itemId == itemId && !e.isFinished);

  Future<bool> _waitForAdmission(String itemId) async {
    while (ref.mounted && _isLive(itemId)) {
      final allowed = !ref.read(wifiOnlyProvider) ||
          await ref.read(downloadNetworkAllowedProvider.future);
      if (!ref.mounted || !_isLive(itemId)) return false;
      ref.read(queuePauseReasonProvider.notifier).set(
        _manualPaused ? 'paused' : !allowed ? 'waiting_wifi' : null);
      if (!_manualPaused && allowed) return true;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (ref.mounted) ref.invalidate(downloadNetworkAllowedProvider);
    }
    return false;
  }

  // Items already given one rate-limit (HTTP 429) backoff retry. Mirrors
  // SpotiFLAC's _rateLimitRetriedItemIds — one delayed retry per item, then
  // the failure is surfaced.
  final Set<String> _rateLimitRetriedItemIds = {};

  @override
  List<DownloadEntry> build() {
    final lifecycle = AppLifecycleListener(onResume: () {
      if (ref.mounted) unawaited(_processQueue());
    });
    ref.onDispose(lifecycle.dispose);
    // Keep the poll alive and merge live progress into our entries.
    ref.listen<AsyncValue<List<DownloadProgress>>>(
      downloadsProvider,
      (_, next) {
        next.whenData(_merge);
      },
    );
    listenSelf((_, next) => _persistFailed(next));
    unawaited(_restoreFailed());
    return [];
  }

  Future<void> _restoreFailed() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!ref.mounted) return;
      final saved = preferences.getStringList(_failedDownloadsKey) ?? [];
      final restored = <DownloadEntry>[];
      final worker = ref.read(nativeDownloadWorkerProvider);
      final completed = <String>{};
      if (saved.isNotEmpty && worker.isAvailable) {
        try {
          final snapshot = await worker.getSnapshot();
          completed.addAll(snapshot?.items.where((item) => item.status == 'done')
              .map((item) => item.itemId) ?? const []);
        } catch (e) {
          debugPrint('[DownloadQueue] startup snapshot unavailable: $e');
        }
      }
      if (!ref.mounted) return;

      final knownIds = {...completed, ...state.map((entry) => entry.itemId)};
      for (final row in saved) {
        try {
          final entry = DownloadEntry._fromFailedJson(
            jsonDecode(row) as Map<String, dynamic>);
          if (entry.itemId.isEmpty || !knownIds.add(entry.itemId)) continue;
          restored.add(entry);
          ref.read(downloadLabelsProvider.notifier).put(entry.itemId, entry.track);
        } catch (e) {
          debugPrint('[DownloadQueue] invalid saved failure: $e');
        }
      }
      _savedFailures = saved;
      _failedPreferences = preferences;
      if (restored.isNotEmpty) state = [...state, ...restored];
      _persistFailed(state);
    } catch (e) {
      debugPrint('[DownloadQueue] failed queue restore unavailable: $e');
    }
  }

  void _persistFailed(List<DownloadEntry> entries) {
    final preferences = _failedPreferences;
    if (preferences == null) return;
    final saved = [
      for (final entry in entries)
        if (entry.status == 'failed') jsonEncode(entry._failedJson()),
    ];
    if (listEquals(_savedFailures, saved)) return;
    _savedFailures = saved;
    _failedWrite = _failedWrite.then((_) async {
      try {
        if (!await preferences.setStringList(_failedDownloadsKey, saved)) {
          debugPrint('[DownloadQueue] failed queue write was rejected');
        }
      } catch (e) {
        debugPrint('[DownloadQueue] failed queue write unavailable: $e');
      }
    });
  }

  Future<bool> enqueue(Track track, {String? service, String? quality, String? playlistName,
      bool bypassDuplicateCheck = false}) async {
    if (_alreadyQueued(track)) return false;
    _addQueued(track, service: service, quality: quality, playlistName: playlistName,
      bypassDuplicateCheck: bypassDuplicateCheck);
    unawaited(_processQueue());
    return true;
  }

  bool _alreadyQueued(Track track) {
    final id = track.id.trim();
    final isrc = normalizeHistoryIsrc(track.isrc);
    return state.any((entry) =>
        (entry.status == 'queued' || entry.status == 'downloading' ||
            entry.status == 'finalizing') &&
        ((id.isNotEmpty && id == entry.track.id.trim()) ||
            (isrc.isNotEmpty && isrc == normalizeHistoryIsrc(entry.track.isrc))));
  }

  Future<({int added, int downloaded, int queued})> enqueueBatch(
    Iterable<Track> tracks, {
    String? service,
    String? quality,
    String? playlistName,
    bool bypassDuplicateCheck = false,
  }) async {
    final candidates = <Track>[];
    var queued = 0;
    for (final track in tracks) {
      if (_alreadyQueued(track)) {
        queued++;
      } else {
        candidates.add(track);
      }
    }
    var downloaded = 0;
    var added = 0;
    if (candidates.isEmpty) return (added: added, downloaded: downloaded, queued: queued);

    List<HistoryEntry?>? history;
    if (!bypassDuplicateCheck) {
      try {
        await Future.wait([
          ref.read(folderOrganizationProvider.notifier).ready,
          ref.read(folderRulesReadyProvider.future),
          ref.read(filenameTemplateProvider.notifier).ready,
          ref.read(albumFolderTemplateProvider.notifier).ready,
        ]);
        if (!ref.mounted) return (added: added, downloaded: downloaded, queued: queued);
        final root = await ref.read(downloadDirProvider.future);
        if (!ref.mounted) return (added: added, downloaded: downloaded, queued: queued);
        final targets = [
          for (final track in candidates)
            _resolveOutputTarget(root, track, quality: quality, playlistName: playlistName).dir,
        ];
        final db = await ref.read(historyDatabaseProvider.future);
        history = await db.findBatch(candidates, strict: true, directories: targets);
      } catch (e) {
        debugPrint('[DownloadQueue] history precheck unavailable: $e');
      }
    }

    for (var i = 0; i < candidates.length && ref.mounted; i++) {
      final track = candidates[i];
      if (_alreadyQueued(track)) {
        queued++;
        continue;
      }
      if (history?[i] != null) {
        downloaded++;
        continue;
      }
      _addQueued(track, service: service, quality: quality, playlistName: playlistName,
        bypassDuplicateCheck: bypassDuplicateCheck);
      added++;
    }
    if (ref.mounted && added > 0) unawaited(_processQueue());
    return (added: added, downloaded: downloaded, queued: queued);
  }

  void _addQueued(Track track, {String? service, String? quality, String? playlistName,
      required bool bypassDuplicateCheck}) {
    final itemId = 'dl_${DateTime.now().microsecondsSinceEpoch}_${track.id}';

    // Register label so QueueItem can resolve track from itemId.
    ref.read(downloadLabelsProvider.notifier).put(itemId, track);

    // Keep the most recently admitted item at the front.
    state = [
      DownloadEntry(
        track: track,
        itemId: itemId,
        status: 'queued',
        progress: 0,
        bytesReceived: 0,
        service: service,
        quality: quality,
        playlistName: playlistName,
        bypassDuplicateCheck: bypassDuplicateCheck,
      ),
      ...state,
    ];

    printAppLog(LogLevel.info, 'Queue',
        'Enqueued ${track.name} – ${track.artists}; service=${service ?? 'auto'}, quality=${quality ?? 'default'}');
  }

  // Mirrors SpotiFLAC's _processQueue(): downloads queued items, preferring
  // the native background worker (Android) and falling back to the
  // Dart-only path for anything the native worker can't run.
  Future<void> _processQueue() async {
    if (!ref.mounted || _isProcessing || _manualPaused) return;
    final queued = state.where((e) => e.status == 'queued').toList();
    if (queued.isEmpty) {
      _coverResolver.clear();
      return;
    }

    _isProcessing = true;
    _nativeRunStopped = false;
    var continueProcessing = true;
    try {
      // Hydrate every option before resolving paths or building either kind of
      // request. These notifiers expose defaults until their startup load ends.
      await Future.wait([
        ref.read(folderOrganizationProvider.notifier).ready,
        ref.read(folderRulesReadyProvider.future),
        ref.read(filenameTemplateProvider.notifier).ready,
        ref.read(albumFolderTemplateProvider.notifier).ready,
        ref.read(artistTagModeProvider.notifier).ready,
        ref.read(metadataSeparatorsProvider.notifier).ready,
        ref.read(excludedDownloadTagsProvider.notifier).ready,
        ref.read(embedMetadataProvider.notifier).ready,
        ref.read(embedCoverProvider.notifier).ready,
        ref.read(embedLyricsProvider.notifier).ready,
        ref.read(autoFallbackProvider.notifier).ready,
        ref.read(writeLrcSidecarProvider.notifier).ready,
        ref.read(saveFolderCoverProvider.notifier).ready,
        ref.read(redownloadFakeHiResProvider.notifier).ready,
        ref.read(autoConvertDownloadsProvider.notifier).ready,
        ref.read(autoConvertFormatProvider.notifier).ready,
        ref.read(autoConvertBitrateProvider.notifier).ready,
        ref.read(autoConvertMaxBitDepthProvider.notifier).ready,
        ref.read(autoConvertMaxSampleRateProvider.notifier).ready,
        ref.read(simultaneousDownloadsProvider.notifier).ready,
        ref.read(wifiOnlyProvider.notifier).ready,
      ]);
      if (!ref.mounted || _manualPaused) return;
      final worker = ref.read(nativeDownloadWorkerProvider);
      final admitted = worker.isAvailable ? await _historyPrecheck(queued) : queued;
      if (!ref.mounted || admitted.isEmpty) return;
      if (worker.isAvailable) {
        continueProcessing = await _runNativeBatch(worker, admitted);
      } else {
        await _runDartFallback(admitted.first);
      }
    } catch (e) {
      printAppLog(LogLevel.error, 'Queue', 'Queue processing failed: $e');
      if (!ref.mounted || _manualPaused) return;
      final ids = queued.map((entry) => entry.itemId).toSet();
      state = state.map((entry) {
        if (entry.status != 'queued' || !ids.contains(entry.itemId)) return entry;
        return entry.copyWith(status: 'failed', error: 'Could not process download: $e');
      }).toList();
    } finally {
      _activeWorker = null;
      _isProcessing = false;
      if (!continueProcessing) _coverResolver.clear();
      if (ref.mounted && continueProcessing) unawaited(_processQueue());
    }
  }

  Future<List<DownloadEntry>> _historyPrecheck(List<DownloadEntry> entries) async {
    try {
      if (entries.every((e) => e.bypassDuplicateCheck)) return entries;
      final root = await ref.read(downloadDirProvider.future);
      if (!ref.mounted) return [];
      final directories = [
        for (final entry in entries)
          _resolveOutputTarget(root, entry.track, quality: entry.quality,
            playlistName: entry.playlistName).dir,
      ];
      final db = await ref.read(historyDatabaseProvider.future);
      final matches = await db.findBatch(entries.map((e) => e.track).toList(),
        strict: true, directories: directories);
      if (!ref.mounted) return [];
      final admitted = <DownloadEntry>[];
      for (var i = 0; i < entries.length; i++) {
        final entry = entries[i];
        if (!_isLive(entry.itemId)) continue;
        final match = matches[i];
        if (entry.bypassDuplicateCheck || match == null) {
          admitted.add(entry);
        } else {
          _setStatus(entry.itemId, 'done', progressIfDone: 1,
              filePath: match.filePath, alreadyInLibrary: true);
        }
      }
      return admitted;
    } catch (e) {
      // Storage failure must not prevent downloading. The engine's existing
      // ISRC/IndexCache check still runs in both execution paths.
      debugPrint('[DownloadQueue] history precheck unavailable: $e');
      return entries;
    }
  }

  Future<({String? path})?> _indexedDuplicate(Track track, String directory) async {
    final isrc = track.isrc?.trim();
    if (isrc == null || isrc.isEmpty) return null;
    try {
      final duplicate = await ref.read(backendBridgeProvider).checkDuplicate(directory, isrc);
      if (!ref.mounted || duplicate['exists'] != true) return null;
      return (path: (duplicate['filepath'] ?? duplicate['path'])?.toString(),);
    } catch (_) {
      return null;
    }
  }

  Future<bool> _skipIndexedDuplicate(DownloadEntry entry, String directory) async {
    if (entry.bypassDuplicateCheck) return false;
    final duplicate = await _indexedDuplicate(entry.track, directory);
    if (!ref.mounted || duplicate == null) return false;
    _setStatus(entry.itemId, 'done', progressIfDone: 1,
      filePath: duplicate.path, alreadyInLibrary: true);
    await _recordCompletedHistory([entry.copyWith(status: 'done',
      filePath: duplicate.path, alreadyInLibrary: true)]);
    return true;
  }

  final Map<String, String> _recordedHistory = {};
  Future<void> _recordCompletedHistory(Iterable<DownloadEntry> entries) async {
    for (final entry in entries.where((e) => e.status == 'done')) {
      final path = entry.filePath;
      if (path == null || path.isEmpty) continue;
      final service = [entry.resolvedService, entry.service, entry.track.source]
          .whereType<String>().where((s) => s.isNotEmpty).firstOrNull ?? '';
      final fingerprint = '$path|$service';
      if (_recordedHistory[entry.itemId] == fingerprint) continue;
      try {
        final db = await ref.read(historyDatabaseProvider.future);
        if (entry.alreadyInLibrary && (await (await db.database).query(
          'history', columns: ['id'], where: 'file_path = ?', whereArgs: [path], limit: 1,
        )).isNotEmpty) {
          _recordedHistory[entry.itemId] = fingerprint;
          continue;
        }
        final stat = await File(path).stat();
        await db.upsert(HistoryEntry(id: entry.itemId, track: entry.track,
          service: service, filePath: path, playlistName: entry.playlistName,
          fileSize: stat.type == FileSystemEntityType.file ? stat.size : null,
          quality: entry.replacedFakeHiRes ? 'cd' : entry.quality, downloadedAt: DateTime.now()));
        _recordedHistory[entry.itemId] = fingerprint;
        if (ref.mounted) ref.read(historyRevisionProvider.notifier).changed();
      } catch (e) {
        printAppLog(LogLevel.warning, 'Queue', 'History recording failed; item=${entry.itemId}; $e');
      }
    }
  }

  /// Resolves where a track is written and under what basename.
  ///
  /// Folders are the app's concern, not the engine's: the engine treats the
  /// filename template as a single basename and flattens any `/` in it (see
  /// [buildRelativeFolder]), so we resolve the directory here and hand it a flat
  /// template. The native engine adapter creates it at the download write
  /// boundary, after the duplicate precheck.
  ({String dir, String template, bool isAlbumFolder}) _resolveOutputTarget(
    String baseDir,
    Track track, {
    String? quality,
    String? playlistName,
  }) {
    return resolveDownloadTarget(baseDir, track,
      mode: ref.read(folderOrganizationProvider),
      rules: ref.read(folderRulesProvider),
      filenameTemplate: ref.read(filenameTemplateProvider),
      albumFolderTemplate: ref.read(albumFolderTemplateProvider),
      quality: quality, playlistName: playlistName);
  }

  static String _yearOf(String? releaseDate) {
    final d = releaseDate?.trim() ?? '';
    return d.length >= 4 ? d.substring(0, 4) : '';
  }

  /// Whether to ask for a container we can read as lossless: only meaningful
  /// when the user picked a FLAC tier *and* the chosen source is known to wrap
  /// FLAC in MP4. Mirrors SpotiFLAC's _shouldRequestContainerConversion.
  bool _wantsContainerConversion(String? service, String? quality) {
    final q = (quality ?? '').toLowerCase();
    if (!q.contains('flac') && !q.contains('lossless')) return false;
    final id = (service ?? '').trim().toLowerCase();
    if (id.isEmpty) return false;
    final exts = ref.read(extensionsProvider).value ?? const <InstalledExtension>[];
    return exts.any((e) =>
        e.enabled &&
        e.hasDownloadProvider &&
        e.id.toLowerCase() == id &&
        e.requiresContainerConversion);
  }

  Future<String?> _prepareDownloadCover(Track track) =>
      _coverResolver.resolve(
        track,
        ref.read(backendBridgeProvider).getProviderMetadata,
      );

  /// The provider to ask first. Archive.org holds its own recordings only, so
  /// it is always the one for them and never a default for anything else.
  String? _serviceFor(DownloadEntry entry, List<String> providers) {
    if (entry.track.source == kArchiveExtensionId &&
        providers.contains(kArchiveExtensionId)) {
      return kArchiveExtensionId;
    }
    final chosen = entry.service;
    if (chosen != null && chosen.isNotEmpty) return chosen;
    return providers.where((id) => id != kArchiveExtensionId).firstOrNull;
  }

  /// A song from a pasted link: the worker fetches that exact file and keeps
  /// its tags and name, so none of the provider or tagging fields apply.
  Map<String, dynamic> _buildImportRequestJson(DownloadEntry entry, String dir) => {
    ...DownloadRequest(
      trackName: entry.track.name,
      artistName: entry.track.artists,
      outputDir: '$dir/Imports',
      downloadRoot: dir,
      itemId: entry.itemId,
      service: 'import',
      useExtensions: false,
      useFallback: false,
      embedMetadata: false,
      embedMaxQualityCover: false,
      embedLyrics: false,
      saveFolderCover: ref.read(saveFolderCoverProvider),
      autoConvertDownloads: ref.read(autoConvertDownloadsProvider),
      autoConvertFormat: ref.read(autoConvertFormatProvider),
      autoConvertBitrate: ref.read(autoConvertBitrateProvider),
      autoConvertMaxBitDepth: ref.read(autoConvertMaxBitDepthProvider),
      autoConvertMaxSampleRate: ref.read(autoConvertMaxSampleRateProvider),
    ).toJson(),
    'import_source': entry.track.importSource,
    'network_concurrency_limit': 2,
  };

  Future<Map<String, dynamic>?> _buildRequestJson(DownloadEntry entry) async {
    final dir = await ref.read(downloadDirProvider.future);
    if (entry.track.importSource != null) {
      return _buildImportRequestJson(entry, dir);
    }
    final dlProviders = (ref.read(extensionsProvider).value ??
            const <InstalledExtension>[])
        .where((e) => e.enabled && e.hasDownloadProvider)
        .map((e) => e.id)
        .toList();

    // Seed provider priority if it's never been set, same as the existing
    // Dart fallback path does per-item -- cheap/idempotent to repeat here.
    try {
      final bridge = ref.read(backendBridgeProvider);
      final current = await bridge.getDownloadPriority();
      if (current.isEmpty && dlProviders.isNotEmpty) {
        await bridge.setDownloadPriority(dlProviders);
      }
    } catch (_) {}

    final resolvedService = _serviceFor(entry, dlProviders);

    String? spotifyId = entry.track.id.isEmpty ? null : entry.track.id;
    String? qobuzId;
    String? tidalId;
    if (entry.track.id.startsWith('qobuz:')) {
      qobuzId = entry.track.id.substring(6);
      spotifyId = null;
    } else if (entry.track.id.startsWith('tidal:')) {
      tidalId = entry.track.id.substring(6);
      spotifyId = null;
    }

    final target = _resolveOutputTarget(dir, entry.track, quality: entry.quality, playlistName: entry.playlistName);

    final coverUrl = await _prepareDownloadCover(entry.track);
    if (!ref.mounted) return null;
    final req = DownloadRequest(
      trackName: entry.track.name,
      artistName: entry.track.artists,
      outputDir: target.dir,
      downloadRoot: dir,
      saveFolderCover: target.isAlbumFolder && ref.read(saveFolderCoverProvider),
      bypassDuplicateCheck: entry.bypassDuplicateCheck,
      filenameFormat: target.template,
      albumName: entry.track.albumName,
      albumArtist: albumArtistForMetadata(
        entry.track.albumArtist, ref.read(folderRulesProvider)),
      isrc: entry.track.isrc,
      spotifyId: spotifyId,
      qobuzId: qobuzId,
      tidalId: tidalId,
      coverUrl: coverUrl,
      durationMs: entry.track.durationMs,
      trackNumber: entry.track.trackNumber,
      discNumber: entry.track.discNumber,
      totalTracks: entry.track.totalTracks,
      totalDiscs: entry.track.totalDiscs,
      releaseDate: entry.track.releaseDate,
      composer: entry.track.composer,
      source: entry.track.source,
      genre: entry.track.genre,
      label: entry.track.label,
      copyright: entry.track.copyright,
      explicit: entry.track.explicit,
      upc: entry.track.upc,
      albumType: entry.track.albumType,
      deezerId: entry.track.deezerId,
      playlistPosition: entry.track.playlistPosition,
      service: resolvedService,
      quality: entry.quality,
      itemId: entry.itemId,
      requiresContainerConversion:
          _wantsContainerConversion(resolvedService, entry.quality),
      embedMetadata: ref.read(embedMetadataProvider),
      embedMaxQualityCover: ref.read(embedCoverProvider),
      embedLyrics: ref.read(embedLyricsProvider),
      useFallback: ref.read(autoFallbackProvider),
      artistTagMode: ref.read(artistTagModeProvider),
      metadataSeparators: ref.read(metadataSeparatorsProvider),
      excludedDownloadTags: ref.read(excludedDownloadTagsProvider),
      writeLrcSidecar: ref.read(writeLrcSidecarProvider),
      redownloadFakeHiRes: ref.read(redownloadFakeHiResProvider),
      autoConvertDownloads: ref.read(autoConvertDownloadsProvider),
      autoConvertFormat: ref.read(autoConvertFormatProvider),
      autoConvertBitrate: ref.read(autoConvertBitrateProvider),
      autoConvertMaxBitDepth: ref.read(autoConvertMaxBitDepthProvider),
      autoConvertMaxSampleRate: ref.read(autoConvertMaxSampleRateProvider),
    );
    final provider = (ref.read(extensionsProvider).value ?? const <InstalledExtension>[])
        .where((e) => e.id == resolvedService).firstOrNull;
    return {...req.toJson(),
      'network_concurrency_limit': provider?.maxConcurrentDownloads ?? 3};
  }

  Future<bool> _runNativeBatch(
    NativeDownloadWorker worker,
    List<DownloadEntry> queued,
  ) async {
    final requests = <Map<String, dynamic>>[];
    final byItemId = {for (final e in queued) e.itemId: e};
    var skippedDuplicate = false;
    // Resolve missing covers in parallel so a batch waits one lookup, not N.
    await Future.wait(queued.map((e) => _prepareDownloadCover(e.track)));
    for (final entry in queued) {
      final json = await _buildRequestJson(entry);
      if (json == null || json['track_name'] == null || json['output_dir'] == null) {
        continue; // gate rejected -- handled by the Dart fallback below
      }
      // Retain the engine index as a secondary signal, and capture its path
      // here: the native duplicate status alone does not carry a file_path.
      if (await _skipIndexedDuplicate(entry, json['output_dir'] as String)) {
        skippedDuplicate = true;
        continue;
      }
      if (!ref.mounted || !state.any((e) => e.itemId == entry.itemId)) continue;
      requests.add(buildNativeWorkerRequest(
        itemId: entry.itemId,
        trackName: entry.track.name,
        artistName: entry.track.artists,
        requestJson: json,
      ));
    }

    if (!ref.mounted) return false;
    if (skippedDuplicate) ref.invalidate(libraryProvider);

    final gateRejected =
        queued.where((e) => !requests.any((r) => r['item_id'] == e.itemId) &&
          state.any((current) => current.itemId == e.itemId && current.status != 'done')).toList();

    var fellBackToStartupTimeout = false;
    var stoppedWithPending = false;
    if (requests.isNotEmpty) {
      final runId = 'run_${DateTime.now().microsecondsSinceEpoch}';
      printAppLog(LogLevel.debug, 'Queue', 'Starting native batch: ${requests.length} items');
      _activeWorker = worker;
      final settings = <String, dynamic>{
        'concurrent_downloads': ref.read(simultaneousDownloadsProvider),
        'wifi_only': ref.read(wifiOnlyProvider),
        'is_paused': _manualPaused,
        // Notification labels come from the same selected locale as queue UI.
        ...ref.read(nativeQueueLabelsProvider),
      };
      try {
        await worker.start(requests, runId: runId, settings: settings);
      } catch (e) {
        printAppLog(LogLevel.error, 'Queue', 'Native worker start failed: $e');
        fellBackToStartupTimeout = true;
      }
      if (!fellBackToStartupTimeout && _manualPaused) await worker.pause();

      // Poll until the native worker reports it's done with this run. If it
      // never even starts within 30s (matching upstream's startup timeout),
      // give up on native execution for this whole batch and fall back to
      // the Dart-only path for every item in it.
      final startedAt = DateTime.now();
      var started = false;
      // Tracks the last time we merged a valid snapshot; used together with
      // `startedAt` so the 30s stall watchdog covers both a run that never
      // starts and a run that goes silent mid-flight (e.g. sustained
      // getSnapshot() exceptions).
      var lastSeenAt = DateTime.now();
      while (ref.mounted && !fellBackToStartupTimeout) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
        if (!ref.mounted) return false;
        NativeWorkerSnapshot? snapshot;
        try {
          snapshot = await worker.getSnapshot();
        } catch (e) {
          debugPrint('[DownloadQueue] getSnapshot() failed: $e');
          snapshot = null;
        }
        if (snapshot == null || snapshot.runId != runId) {
          final stalledSince = started ? lastSeenAt : startedAt;
          if (DateTime.now().difference(stalledSince) > const Duration(seconds: 30)) {
            fellBackToStartupTimeout = true;
            break;
          }
          continue;
        }
        started = true;
        lastSeenAt = DateTime.now();
        _mergeNativeSnapshot(snapshot, byItemId);
        await _recordCompletedHistory(byItemId.values);
        // Native publishes done + final file_path together before its final
        // non-running snapshot; progress-only done may arrive earlier.
        if (!snapshot.isRunning) {
          stoppedWithPending = snapshot.items.any((i) =>
              byItemId.containsKey(i.itemId) && i.status == 'queued');
          _nativeRunStopped = stoppedWithPending;
          break;
        }
      }
      _activeWorker = null;
      if (!ref.mounted) return false;
      for (final id in byItemId.keys) {
        if (!state.any((e) => e.itemId == id)) _recordedHistory.remove(id);
      }
      ref.read(queuePauseReasonProvider.notifier).set(_manualPaused ? 'paused' : null);
      ref.invalidate(libraryProvider);
    }

    final fallbackEntries = fellBackToStartupTimeout
        ? [...gateRejected, ...queued.where((e) => requests.any((r) => r['item_id'] == e.itemId))]
        : gateRejected;
    for (final entry in fallbackEntries) {
      await _runDartFallback(entry, historyChecked: true);
    }
    return !stoppedWithPending;
  }

  void _mergeNativeSnapshot(
    NativeWorkerSnapshot snapshot,
    Map<String, DownloadEntry> byItemId,
  ) {
    final nativeManualPause = snapshot.pauseReason == 'paused';
    if (_pendingPause == nativeManualPause) _pendingPause = null;
    if (_pendingPause == null) _manualPaused = nativeManualPause;
    ref.read(queuePauseReasonProvider.notifier).set(_manualPaused
        ? 'paused' : snapshot.pauseReason == 'waiting_wifi' ? 'waiting_wifi' : null);
    if (!snapshot.items.any((i) => byItemId.containsKey(i.itemId))) return;
    // Run-owned entries outlive cleared UI rows, so a late final path still
    // reaches history. Only entries still visible are published to queue UI.
    final visible = {for (final entry in state) entry.itemId: entry};
    for (final item in snapshot.items) {
      final entry = visible[item.itemId] ?? byItemId[item.itemId];
      if (entry != null && byItemId.containsKey(item.itemId)) {
        byItemId[item.itemId] = _applyNativeItemState(entry, item);
      }
    }
    state = [for (final entry in state) byItemId[entry.itemId] ?? entry];

    // Native worker reported a rate-limit (HTTP 429) failure — give it one
    // delayed retry so the shared API's limit resets, instead of hard-failing.
    for (final item in snapshot.items) {
      final e = visible.containsKey(item.itemId) ? byItemId[item.itemId] : null;
      if (e != null && item.status == 'failed' && e.status == 'failed' &&
          shouldRetryRateLimit(errorType: e.errorType, error: e.error) &&
          !_rateLimitRetriedItemIds.contains(e.itemId)) {
        unawaited(_handleRateLimited(e.itemId, e.error ?? ''));
      }
    }
  }

  DownloadEntry _applyNativeItemState(DownloadEntry entry, NativeWorkerItemState item) {
    // Only a file that was finished before the cancel got through changes this.
    if (entry.status == 'cancelled' && item.status != 'done') return entry;
    // Late terminal snapshots may supply the error/service missing in progress.
    if ((entry.status == 'done' || entry.status == 'failed') &&
        entry.status != item.status &&
        !(entry.status == 'done' && _existingLibraryPath(item.error) != null) &&
        !(entry.status == 'failed' && item.status == 'done')) {
      return entry;
    }
    final existingPath = item.status == 'failed'
        ? _existingLibraryPath(item.error)
        : null;
    final updated = entry.copyWith(
      status: existingPath != null
          ? 'done'
          : item.status == 'failed' && _wasCancelled(item.errorType)
          ? 'cancelled'
          : item.status,
      progress: existingPath != null ? 1.0 : item.progress,
      bytesReceived: item.bytesReceived,
      totalBytes: item.bytesTotal > 0 ? item.bytesTotal : entry.totalBytes,
      error: foldRetryAfterSeconds(item.error, item.retryAfterSeconds),
      errorType: item.errorType,
      providersTried: item.providersTried,
      verificationService: item.service,
      resolvedService: item.resolvedService,
      filePath: existingPath ?? item.filePath,
      replacedFakeHiRes: item.replacedFakeHiRes,
      alreadyInLibrary: existingPath != null ||
          (item.status == 'done' && item.alreadyExists) || entry.alreadyInLibrary,
    );
    _logTransition(entry, updated, filePath: updated.filePath);
    return updated;
  }

  // The original single-item Dart download path -- now the fallback used
  // for non-Android platforms, items the native worker's gate rejects, and
  // runs whose native snapshot stalls. This Dart fallback does not run the
  // fake Hi-Res auto-check or CD redownload (native worker only).
  Future<void> _runDartFallback(DownloadEntry next,
      {bool historyChecked = false}) async {
    if (!ref.mounted || !_isLive(next.itemId)) return;
    if (next.track.importSource != null) {
      // Only the Android worker can fetch these; the engine would search for a
      // different file by name instead.
      _setStatus(next.itemId, 'failed',
          error: 'The background download service did not start');
      return;
    }
    if (!historyChecked && (await _historyPrecheck([next])).isEmpty) return;
    if (!ref.mounted) return;
    _setStatus(next.itemId, 'downloading');
    DownloadEntry? completed;
    try {
      if (!ref.mounted || !_isLive(next.itemId)) return;
      if (_manualPaused || ref.read(wifiOnlyProvider)) {
        _setStatus(next.itemId, 'queued');
        if (!await _waitForAdmission(next.itemId)) return;
        _setStatus(next.itemId, 'downloading');
      }
      printAppLog(LogLevel.debug, 'Queue', 'Starting Dart fallback: ${next.itemId}');
      final dir = await ref.read(downloadDirProvider.future);
      final bridge = ref.read(backendBridgeProvider);
      final dlProviders = (ref.read(extensionsProvider).value ??
              const <InstalledExtension>[])
          .where((e) => e.enabled && e.hasDownloadProvider)
          .map((e) => e.id)
          .toList();

      try {
        final current = await bridge.getDownloadPriority();
        if (current.isEmpty && dlProviders.isNotEmpty) {
          await bridge.setDownloadPriority(dlProviders);
        }
      } catch (_) {}

      final target = _resolveOutputTarget(dir, next.track, quality: next.quality, playlistName: next.playlistName);

      if (await _skipIndexedDuplicate(next, target.dir)) throw _DuplicateSkipped();

      final resolvedService = _serviceFor(next, dlProviders);

      String? spotifyId = next.track.id.isEmpty ? null : next.track.id;
      String? qobuzId;
      String? tidalId;
      if (next.track.id.startsWith('qobuz:')) {
        qobuzId = next.track.id.substring(6);
        spotifyId = null;
      } else if (next.track.id.startsWith('tidal:')) {
        tidalId = next.track.id.substring(6);
        spotifyId = null;
      }

      final embedMetadata = ref.read(embedMetadataProvider);
      final embedCover = ref.read(embedCoverProvider);
      final embedLyrics = ref.read(embedLyricsProvider);
      final excludedTags = ref.read(excludedDownloadTagsProvider);

      final coverUrl = await _prepareDownloadCover(next.track);
      if (!ref.mounted || !_isLive(next.itemId)) return;
      final req = DownloadRequest(
        trackName: next.track.name,
        artistName: next.track.artists,
        outputDir: target.dir,
        downloadRoot: dir,
        saveFolderCover: target.isAlbumFolder && ref.read(saveFolderCoverProvider),
        bypassDuplicateCheck: next.bypassDuplicateCheck,
        filenameFormat: target.template,
        albumName: next.track.albumName,
        albumArtist: albumArtistForMetadata(
          next.track.albumArtist, ref.read(folderRulesProvider)),
        isrc: next.track.isrc,
        spotifyId: spotifyId,
        qobuzId: qobuzId,
        tidalId: tidalId,
        coverUrl: coverUrl,
        durationMs: next.track.durationMs,
        trackNumber: next.track.trackNumber,
        discNumber: next.track.discNumber,
        totalTracks: next.track.totalTracks,
        totalDiscs: next.track.totalDiscs,
        releaseDate: next.track.releaseDate,
        composer: next.track.composer,
        source: next.track.source,
        genre: next.track.genre,
        label: next.track.label,
        copyright: next.track.copyright,
        explicit: next.track.explicit,
        upc: next.track.upc,
        albumType: next.track.albumType,
        deezerId: next.track.deezerId,
        playlistPosition: next.track.playlistPosition,
        service: resolvedService,
        quality: next.quality,
        itemId: next.itemId,
        requiresContainerConversion:
            _wantsContainerConversion(resolvedService, next.quality),
        embedMetadata: embedMetadata,
        embedMaxQualityCover: embedCover,
        embedLyrics: embedLyrics,
        useFallback: ref.read(autoFallbackProvider),
        artistTagMode: ref.read(artistTagModeProvider),
        metadataSeparators: ref.read(metadataSeparatorsProvider),
        excludedDownloadTags: excludedTags,
        writeLrcSidecar: ref.read(writeLrcSidecarProvider),
      );

      final res = await bridge.downloadByStrategy(req);
      final failed = res['success'] == false ||
          (res['error'] != null && '${res['error']}'.isNotEmpty) ||
          (res['status']?.toString().toLowerCase().contains('error') ?? false) ||
          (res['status']?.toString().toLowerCase().contains('fail') ?? false) ||
          (res['status']?.toString().toLowerCase().contains('cancel') ?? false);
      final retryAfter = (res['retry_after_seconds'] as num?)?.toInt() ?? 0;
      final err = foldRetryAfterSeconds(
          res['error']?.toString() ?? res['error_type']?.toString(), retryAfter);
      final existingPath = failed
          ? _existingLibraryPath(res['error']?.toString())
          : null;
      if (existingPath != null) {
        completed = next.copyWith(status: 'done', filePath: existingPath, alreadyInLibrary: true);
        _setStatus(next.itemId, 'done', progressIfDone: 1.0,
            filePath: existingPath, alreadyInLibrary: true);
        ref.invalidate(libraryProvider);
        return;
      }
      final resultService = res['service']?.toString();
      if (failed &&
          shouldRetryRateLimit(
              errorType: res['error_type']?.toString(), error: err) &&
          await _handleRateLimited(next.itemId, err ?? '')) {
        return; // one delayed retry scheduled; don't surface the failure yet
      }
      if (!failed) {
        // Some sources (Amazon's FLAC tier) deliver a FLAC stream wrapped in
        // MP4. Unwrap it before tagging so it gets the FLAC path, not the lossy
        // one, and so the library reports it as lossless.
        final finalCover = embedCover
            ? coverUrl ?? normalizeRemoteCover(res['cover_url'])
            : null;
        await _unwrapMp4Flac(
          bridge: bridge,
          res: res,
          track: next.track,
          coverUrl: finalCover,
          embedMetadata: embedMetadata,
          excludedTags: excludedTags,
        );
        // Direct FLAC is tagged in the engine. Non-FLAC downloads
        // (Opus/M4A/MP3) are tagged here via FFmpeg.
        await _embedNonFlacMetadata(
          bridge: bridge,
          res: res,
          track: next.track,
          embedMetadata: embedMetadata,
          coverUrl: finalCover,
          embedLyrics: embedLyrics,
          excludedTags: excludedTags,
        );
        if (req.writeLrcSidecar) {
          await _writeLrcSidecar(bridge, res, next.track);
        }
        if (req.saveFolderCover && res['already_exists'] != true) {
          await writeFolderCover(
            outputDir: req.outputDir,
            filePath: res['file_path']?.toString(),
            coverUrl: coverUrl ?? normalizeRemoteCover(res['cover_url']),
          );
        }
      }
      _setStatus(
        next.itemId,
        failed ? 'failed' : 'done',
        progressIfDone: failed ? null : 1.0,
        filePath: res['file_path']?.toString(),
        error: failed ? (err?.isNotEmpty == true ? err : 'unknown') : null,
        errorType: failed ? res['error_type']?.toString() : null,
        providersTried: failed ? (res['providers_tried'] as num?)?.toInt() : null,
        verificationService:
            failed && (resultService?.isNotEmpty ?? false) ? resultService : null,
        resolvedService:
            !failed && (resultService?.isNotEmpty ?? false) ? resultService : null,
      );
      if (!failed) {
        completed = next.copyWith(status: 'done', filePath: res['file_path']?.toString(),
          resolvedService: resultService);
        ref.invalidate(libraryProvider);
      }
    } on _DuplicateSkipped {
      // Item skipped — status already set to done above.
      if (ref.mounted) ref.invalidate(libraryProvider);
    } catch (e) {
      _setStatus(next.itemId, 'failed', error: e.toString());
    } finally {
      if (ref.mounted && completed != null) await _recordCompletedHistory([completed]);
    }
  }

  /// Decrypts an MP4-delivered download and unwraps its FLAC, rewriting
  /// `res['file_path']` in place so the tagging, sidecar and library steps that
  /// follow all see the finished file.
  ///
  /// The Go backend already skipped its native FLAC tagger for this download
  /// (the file was still MP4 at the time), so the result is tagged here.
  Future<void> _unwrapMp4Flac({
    required BackendBridge bridge,
    required Map<String, dynamic> res,
    required Track track,
    required String? coverUrl,
    required bool embedMetadata,
    required Set<String> excludedTags,
  }) async {
    final flacPath = await ContainerRemuxService.finalizeDownload(res);
    if (flacPath == null) return; // nothing to decrypt/unwrap

    res['file_path'] = flacPath;
    debugPrint('[DownloadQueue] finalized MP4 download to: $flacPath');

    if (!flacPath.toLowerCase().endsWith('.flac')) return;
    if (!embedMetadata) return;
    String? coverPath;
    try {
      if (coverUrl != null) {
        coverPath = await _downloadCoverToTemp(coverUrl);
      }
      final result = await bridge.editFileMetadata(flacPath, {
        'cover_path': ?coverPath,
        'title': track.name,
        'artist': track.artists,
        if (track.albumName != null) 'album': track.albumName!,
        'albumArtist': ?albumArtistForMetadata(
          track.albumArtist, ref.read(folderRulesProvider)),
        if (track.trackNumber != null) 'trackNumber': '${track.trackNumber}',
        if (track.releaseDate != null) 'year': _yearOf(track.releaseDate),
        if (track.isrc != null) 'isrc': track.isrc!,
        // Remuxing copies the container's tags; an empty value clears one.
        for (final tag in excludedTags) tag: '',
      });
      if (result['success'] == false || result['error'] != null) {
        debugPrint('[DownloadQueue] tagging finalized FLAC failed: ${result['error']}');
      }
    } catch (e) {
      // Tagging is a bonus; an untagged lossless file still beats ciphertext
      // labelled as hi-res, so never fail the download over it.
      debugPrint('[DownloadQueue] tagging finalized FLAC failed: $e');
    } finally {
      await _deleteTempCover(coverPath);
    }
  }

  /// Tags a freshly downloaded NON-FLAC file (Opus/M4A/MP3) via FFmpeg. FLAC is
  /// handled natively in the Go backend, so this is a no-op for FLAC.
  Future<void> _embedNonFlacMetadata({
    required BackendBridge bridge,
    required Map<String, dynamic> res,
    required Track track,
    required bool embedMetadata,
    required String? coverUrl,
    required bool embedLyrics,
    required Set<String> excludedTags,
  }) async {
    if (!embedMetadata) return;
    final filePath = res['file_path']?.toString() ?? '';
    if (filePath.isEmpty ||
        filePath.startsWith('content://') ||
        filePath.startsWith('/proc/self/fd/') ||
        !FfmpegMetadataService.isNonFlacEmbeddable(filePath)) {
      return;
    }
    if (!await File(filePath).exists()) return;

    final metadata = <String, String>{
      if (track.name.isNotEmpty) 'TITLE': track.name,
      if (track.artists.isNotEmpty) 'ARTIST': track.artists,
      if ((track.albumName ?? '').isNotEmpty) 'ALBUM': track.albumName!,
      'ALBUMARTIST': ?albumArtistForMetadata(
        track.albumArtist, ref.read(folderRulesProvider)),
      if ((track.releaseDate ?? '').isNotEmpty) 'DATE': track.releaseDate!,
      if ((track.isrc ?? '').isNotEmpty) 'ISRC': track.isrc!,
      if ((track.genre ?? '').isNotEmpty) 'GENRE': track.genre!,
      if ((track.label ?? '').isNotEmpty) 'ORGANIZATION': track.label!,
      if ((track.copyright ?? '').isNotEmpty) 'COPYRIGHT': track.copyright!,
      if ((track.composer ?? '').isNotEmpty) 'COMPOSER': track.composer!,
      if ((track.trackNumber ?? 0) > 0) 'TRACKNUMBER': '${track.trackNumber}',
      if ((track.discNumber ?? 0) > 0) 'DISCNUMBER': '${track.discNumber}',
    };
    removeExcludedVorbisTags(metadata, excludedTags);

    if (embedLyrics) {
      try {
        final isProviderId =
            track.id.startsWith('qobuz:') || track.id.startsWith('tidal:');
        final lrc = await bridge.getLyricsLRC(
          spotifyId: isProviderId ? '' : track.id,
          trackName: track.name,
          artistName: track.artists,
          durationMs: track.durationMs ?? 0,
        );
        final trimmed = lrc.trim();
        if (trimmed.isNotEmpty && trimmed != '[instrumental:true]') {
          metadata['LYRICS'] = trimmed;
        }
      } catch (_) {
        // Lyrics are best-effort; ignore failures.
      }
    }

    final coverPath = coverUrl == null ? null : await _downloadCoverToTemp(coverUrl);

    try {
      await FfmpegMetadataService.embed(
        filePath: filePath,
        metadata: metadata,
        coverPath: coverPath,
      );
    } catch (e) {
      debugPrint('[DownloadQueue] non-FLAC metadata embedding failed: $e');
    } finally {
      await _deleteTempCover(coverPath);
    }
  }

  /// Writes a `.lrc` sidecar next to the downloaded file, using lyrics
  /// fetched online. Best-effort: never fails the download.
  Future<void> _writeLrcSidecar(
      BackendBridge bridge, Map<String, dynamic> res, Track track) async {
    try {
      final filePath = res['file_path']?.toString() ?? '';
      if (filePath.isEmpty ||
          filePath.startsWith('content://') ||
          filePath.startsWith('/proc/self/fd/')) {
        return;
      }
      if (!await File(filePath).exists()) return;
      final isProviderId =
          track.id.startsWith('qobuz:') || track.id.startsWith('tidal:');
      // CRITICAL: fetch ONLINE (no filePath). The Go GetLyricsLRC only reads
      // already-embedded lyrics when filePath is set and returns "" on miss —
      // and nothing is embedded yet at this point — so passing filePath here
      // would make the sidecar silently never write. Empty filePath = online.
      final lrc = await bridge.getLyricsLRC(
        spotifyId: isProviderId ? '' : track.id,
        trackName: track.name,
        artistName: track.artists,
        durationMs: track.durationMs ?? 0,
      );
      final trimmed = lrc.trim();
      if (trimmed.isEmpty || trimmed == '[instrumental:true]') return;
      // Strip only a real extension: the last '.' must come after the last '/'
      // (a dotted directory name with an extensionless file must not corrupt the path).
      final slash = filePath.lastIndexOf('/');
      final dot = filePath.lastIndexOf('.');
      final base = dot > slash ? filePath.substring(0, dot) : filePath;
      await File('$base.lrc').writeAsString(trimmed, encoding: utf8);
    } catch (_) {
      // Sidecar is best-effort; never fail the download.
    }
  }

  /// Downloads a cover image to a temp file. Returns the path, or null on error.
  Future<String?> _downloadCoverToTemp(String url) async {
    String? path;
    try {
      final resp = await http.get(Uri.parse(url)).timeout(const Duration(seconds: 10));
      if (resp.statusCode != 200 || resp.bodyBytes.isEmpty) {
        debugPrint('[DownloadQueue] Cover download failed: HTTP ${resp.statusCode} or empty body');
        return null;
      }
      final dir = await getTemporaryDirectory();
      final ext = url.toLowerCase().contains('.png') ? '.png' : '.jpg';
      path =
          '${dir.path}${Platform.pathSeparator}cover_${DateTime.now().microsecondsSinceEpoch}$ext';
      await File(path).writeAsBytes(resp.bodyBytes);
      return path;
    } catch (e) {
      debugPrint('[DownloadQueue] Cover download failed: $e');
      await _deleteTempCover(path);
      return null;
    }
  }

  Future<void> _deleteTempCover(String? path) async {
    if (path == null) return;
    try {
      await File(path).delete();
    } catch (e) {
      debugPrint('[DownloadQueue] Temporary cover cleanup failed: $e');
    }
  }

  void retry(String itemId) => _requeue(itemId);

  void downloadAnyway(String itemId) => _requeue(itemId, bypassDuplicateCheck: true);

  void _requeue(String itemId, {bool bypassDuplicateCheck = false}) {
    final entry = state.where((e) => e.itemId == itemId).firstOrNull;
    if (entry == null || _alreadyQueued(entry.track)) return;
    _removeLocal(itemId);
    _addQueued(entry.track, service: entry.service, quality: entry.quality, playlistName: entry.playlistName,
      bypassDuplicateCheck: bypassDuplicateCheck || entry.bypassDuplicateCheck);
    unawaited(_processQueue());
  }

  /// Stops a download but keeps its row, so it can be started again.
  void cancel(String itemId) {
    if (state.any((e) => e.itemId == itemId && e.isFinished)) return;
    _samples.remove(itemId);
    _setStatus(itemId, 'cancelled');
    _stopDownload(itemId);
  }

  void remove(String itemId) {
    _removeLocal(itemId);
    _stopDownload(itemId);
  }

  /// Goes through the service while it runs: only it can stop a link import.
  void _stopDownload(String itemId) {
    final worker = _activeWorker;
    final bridge = ref.read(backendBridgeProvider);
    unawaited(() async {
      try {
        if (worker != null) {
          try {
            await worker.cancelItem(itemId);
            return;
          } catch (_) {
            // The service may already have stopped.
          }
        }
        await bridge.cancelDownload(itemId);
      } catch (_) {
        // Cancellation is best effort.
      }
    }());
  }

  /// Returns the download state for a track by its [trackId].
  /// If the track has multiple entries, active/queued entries take priority
  /// over terminal (done/failed) entries.
  TrackDownloadState stateForTrack(String trackId) {
    final matches = state.where((e) => e.track.id == trackId);
    if (matches.isEmpty) return TrackDownloadState.idle;
    // Prefer the active entry if any.
    final active = matches.firstWhere(
      (e) => e.status == 'queued' ||
          e.status == 'downloading' ||
          e.status == 'finalizing',
      orElse: () => matches.first,
    );
    return switch (active.status) {
      'queued' => TrackDownloadState.queued,
      'downloading' || 'finalizing' => TrackDownloadState.active,
      'done' => TrackDownloadState.done,
      'failed' => TrackDownloadState.failed,
      _ => TrackDownloadState.idle,
    };
  }

  void _merge(List<DownloadProgress> items) {
    if (state.isEmpty) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final byId = {for (final p in items) p.itemId: p};

    state = [
      for (final entry in state)
        _mergeEntry(entry, byId[entry.itemId], nowMs),
    ];
  }

  DownloadEntry _mergeEntry(
    DownloadEntry entry,
    DownloadProgress? p,
    int nowMs,
  ) {
    // Late engine progress cannot revive an item requeued by native stop.
    if (_nativeRunStopped && entry.status == 'queued') return entry;
    if (entry.isFinished) return entry;
    // No matching backend progress yet — keep current state.
    if (p == null) return entry;

    // Derive total bytes from progress ratio.
    final int? totalBytes = (p.progress > 0 && p.bytesReceived > 0)
        ? (p.bytesReceived / p.progress).round()
        : entry.totalBytes;

    // Compute speed + ETA from samples.
    double? speed;
    Duration? eta;
    final prev = _samples[entry.itemId];
    if (prev != null) {
      final timeDeltaMs = nowMs - prev.atMs;
      final bytesDelta = p.bytesReceived - prev.bytes;
      if (timeDeltaMs > 0 && bytesDelta > 0) {
        speed = bytesDelta / (timeDeltaMs / 1000.0);
        if (totalBytes != null && speed > 0) {
          final remaining = totalBytes - p.bytesReceived;
          eta = Duration(
            seconds: (remaining / speed).round().clamp(0, 86400),
          );
        }
      }
    }
    _samples[entry.itemId] = Sample(p.bytesReceived, nowMs);

    // Map backend status string to our known keywords.
    final status = _mapStatus(p.status, fallback: entry.status);

    final updated = entry.copyWith(
      status: status,
      progress: p.progress,
      bytesReceived: p.bytesReceived,
      totalBytes: totalBytes,
      speedBytesPerSec: speed,
      eta: eta,
    );
    _logTransition(entry, updated);
    return updated;
  }

  /// Maps a raw backend status string to a keyword understood by QueueItem's
  /// _resolveState: 'downloading' | 'finalizing' | 'done' | 'failed' |
  /// 'cancelled' | 'queued'.
  static String _mapStatus(String raw, {required String fallback}) {
    final s = raw.toLowerCase();
    if (s.contains('cancel')) { return 'cancelled'; }
    if (s.contains('download')) { return 'downloading'; }
    if (s.contains('metadata') ||
        s.contains('finaliz') ||
        s.contains('process') ||
        s.contains('writ')) { return 'finalizing'; }
    if (s.contains('complet') || s.contains('done') || s.contains('success')) {
      return 'done';
    }
    if (s.contains('fail') || s.contains('error')) { return 'failed'; }
    if (s.contains('queue') || s.contains('pending') || s.contains('wait')) {
      return 'queued';
    }
    return fallback;
  }

  void _setStatus(String itemId, String status,
      {double? progressIfDone, String? error, String? errorType, int? providersTried,
      String? verificationService,
      String? resolvedService, String? filePath, bool? alreadyInLibrary}) {
    state = state.map((entry) {
      if (entry.itemId != itemId) return entry;
      if (entry.status == 'cancelled' && status != 'done') return entry;
      if (status == 'failed' && _wasCancelled(errorType)) status = 'cancelled';
      final updated = entry.copyWith(
        status: status,
        progress: progressIfDone ?? entry.progress,
        error: error,
        errorType: errorType,
        providersTried: providersTried,
        verificationService: verificationService,
        resolvedService: resolvedService,
        filePath: filePath,
        alreadyInLibrary: alreadyInLibrary,
      );
      _logTransition(entry, updated, filePath: filePath);
      return updated;
    }).toList();
  }

  /// Logs terminal transitions once per attempt across progress/result paths.
  /// Completion progress has no path/service: log pending immediately. Failure
  /// logs wait for details to distinguish destination collisions from errors.
  void _logTransition(DownloadEntry before, DownloadEntry after,
      {String? filePath}) {
    if (before.status != after.status && after.status == 'queued') {
      // The automatic rate-limit retry reuses itemId for a new attempt.
      _loggedLifecycleEvents.remove(after.itemId);
    }
    if (after.status == 'cancelled' && before.status != 'cancelled') {
      printAppLog(LogLevel.info, 'Queue', 'Cancelled; item=${after.itemId}');
    }
    if (after.status != 'done' && after.status != 'failed') return;
    final logged = _loggedLifecycleEvents.putIfAbsent(after.itemId, () => {});
    // Progress carries no error details. Wait for the result/snapshot so a
    // destination collision can become a duplicate skip without a Failed log.
    if (after.status == 'failed' && after.error == null) return;
    if (logged.add(after.status)) {
      if (after.status == 'done') {
        if (after.alreadyInLibrary) {
          printAppLog(LogLevel.info, 'Queue',
              'Duplicate skip; item=${after.itemId}; file=${after.filePath ?? 'pending'}');
        } else {
          final service = after.resolvedService?.isNotEmpty == true
              ? after.resolvedService : 'pending';
          printAppLog(LogLevel.info, 'Queue',
              'Completed service=$service; file=${filePath?.isNotEmpty == true ? filePath : 'pending'}');
        }
      } else {
        final service = after.verificationService ?? after.service ?? 'auto';
        printAppLog(LogLevel.error, 'Queue',
            'Failed service=$service; item=${after.itemId}; ${after.error ?? 'unknown'}');
      }
    }
    if (after.status == 'failed' &&
        failureNeedsVerification(
            errorType: after.errorType, error: after.error) &&
        logged.add('verification')) {
      final service = after.verificationService ?? after.service ?? 'auto';
      printAppLog(LogLevel.warning, 'Queue',
          'Verification required for service/extension=$service; item=${after.itemId}');
    }
  }

  void _removeLocal(String itemId) {
    state = [for (final e in state) if (e.itemId != itemId) e];
    _samples.remove(itemId);
    _loggedLifecycleEvents.remove(itemId);

  }

  // --- Rate-limit (HTTP 429) backoff — ported from SpotiFLAC ---------------

  /// Gives a rate-limited item ONE delayed retry (mirrors upstream's
  /// _handleRateLimitedDownload): shows it as retrying, waits out the backoff so
  /// the shared API's limit resets, then re-queues it. Returns whether a retry
  /// was scheduled (false once the item has already used its one retry). The
  /// wait intentionally blocks the sequential queue so we stop hammering the API.
  Future<bool> _handleRateLimited(String itemId, String errorMsg) async {
    if (_rateLimitRetriedItemIds.contains(itemId)) return false;
    _rateLimitRetriedItemIds.add(itemId);
    final delay = rateLimitBackoffDelay(errorMsg);
    printAppLog(LogLevel.warning, 'Queue',
        'Rate-limit retry scheduled in ${delay.inSeconds}s; item=$itemId; $errorMsg');
    _setStatus(itemId, 'downloading',
        error: 'Rate limited · retrying after ${delay.inSeconds}s');
    await Future<void>.delayed(delay);
    if (!state.any((e) => e.itemId == itemId && e.status != 'cancelled')) {
      return true; // removed or cancelled meanwhile
    }
    _setStatus(itemId, 'queued', error: null);
    unawaited(_processQueue());
    return true;
  }
}

final nativeDownloadWorkerProvider =
    Provider<NativeDownloadWorker>((ref) => NativeDownloadWorker());

final downloadQueueProvider =
    NotifierProvider<DownloadQueueController, List<DownloadEntry>>(
  DownloadQueueController.new,
);

/// True when [err] is an API rate-limit (HTTP 429 / "rate limit" / "too many
/// requests"). The backend surfaces these as e.g. "All providers failed. qobuz-web
/// reported HTTP 429 for https://api.zarz.moe/...".
bool isRateLimitError(String? err) {
  if (err == null) return false;
  final l = err.toLowerCase();
  return l.contains('rate limit') ||
      l.contains('rate_limit') ||
      l.contains('too many requests') ||
      l.contains('http 429') ||
      l.contains('status 429') ||
      // A track id may end in the same digits.
      RegExp(r'\b429(?: for |:|;)').hasMatch(l);
}

/// Longest wait the queue takes on itself; also the backoff's upper bound.
const _maxRateLimitWaitSeconds = 300;

/// Whether a failed download gets the queue's one delayed retry. The engine
/// has already used its own retries for the types it names here, and a new
/// attempt would only open another request while the server asks for patience.
bool shouldRetryRateLimit({String? errorType, String? error}) {
  final type = errorType?.trim().toLowerCase();
  switch (type) {
    case 'clock_skew' ||
          'server_busy' ||
          'rate_limited' ||
          'transfer_pending' ||
          'verification_required':
      return false;
  }
  final requested = _requestedRetrySeconds(error ?? '');
  if (requested != null && requested > _maxRateLimitWaitSeconds) return false;
  return type == 'rate_limit' || isRateLimitError(error);
}

int? _requestedRetrySeconds(String errorMsg) {
  final match = RegExp(
    r'retry[- ]?after(?: seconds)?[:= ]+(\d+)',
    caseSensitive: false,
  ).firstMatch(errorMsg);
  return match == null ? null : int.tryParse(match.group(1)!);
}

/// Backoff before a rate-limit retry: honours a `Retry-After: N` in the error
/// message, else 30s, clamped to 5–300s. Mirrors upstream's
/// _rateLimitBackoffDelay.
Duration rateLimitBackoffDelay(String errorMsg) {
  final seconds = (_requestedRetrySeconds(errorMsg) ?? 30)
      .clamp(5, _maxRateLimitWaitSeconds)
      .toInt();
  return Duration(seconds: seconds);
}

/// Folds a backend `retry_after_seconds` value into [err] as a `retry-after: N`
/// suffix so [rateLimitBackoffDelay] honors the server's Retry-After instead of
/// the 30s default (which retries too early and gets the IP re-throttled). The
/// backend already carries this value in its result JSON, but it isn't always in
/// the error string that reaches the backoff parser. Mirrors SpotiFLAC, which
/// appends the same token before computing the backoff. No-op when [seconds] <= 0,
/// [err] is null/empty, or a retry-after token is already present.
String? foldRetryAfterSeconds(String? err, int seconds) {
  if (err == null || err.isEmpty || seconds <= 0) return err;
  if (err.toLowerCase().contains('retry-after')) return err;
  return '$err retry-after: $seconds';
}

// Only this upstream destination-collision error means the final file exists.
String? _existingLibraryPath(String? error) {
  const prefix = 'resolve album folder: open ';
  const suffix = ': file exists';
  if (error == null || !error.startsWith(prefix) || !error.endsWith(suffix)) {
    return null;
  }
  final path = error.substring(prefix.length, error.length - suffix.length);
  return path.isNotEmpty ? path : null;
}
