import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lossless_music_download/services/history_database.dart';
import 'package:lossless_music_download/providers/download_history_provider.dart';

import 'package:flutter/widgets.dart';
import 'package:lossless_music_download/services/app_log.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/models/download_request.dart';
import 'package:lossless_music_download/models/download_progress.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/providers/download_dir_provider.dart';
import 'package:lossless_music_download/providers/download_options_provider.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/services/native_download_worker.dart';
import 'package:lossless_music_download/widgets/track_tile.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _UnusedBridge extends BackendBridge {
  @override
  Future<void> setDownloadDirectory(String path) async {}
  @override
  Future<void> allowDownloadDir(String path) async {}
}

class _CoverBridge extends _UnusedBridge {
  final calls = <(String, String, String)>[];

  @override
  Future<Map<String, dynamic>?> getProviderMetadata(
      String providerId, String resourceType, String resourceId) async {
    calls.add((providerId, resourceType, resourceId));
    return {
      'track': {'cover_url': '//example.com/track.jpg', 'isrc': 'USAB12300001'},
    };
  }
}

class _FakeNativeWorker extends NativeDownloadWorker {
  final List<List<Map<String, dynamic>>> startedBatches = [];
  NativeWorkerSnapshot? snapshotToReturn;
  Map<String, dynamic>? settingsReceived;

  /// When set, every started item is reported with this state instead of
  /// the default 'done' — used to simulate failures.
  NativeWorkerItemState Function(String itemId)? failItemsWith;

  @override
  bool get isAvailable => true;

  @override
  Future<void> start(List<Map<String, dynamic>> requests, {required String runId, Map<String, dynamic> settings = const {}}) async {
    startedBatches.add(requests);
    settingsReceived = settings;
    snapshotToReturn = NativeWorkerSnapshot(
      runId: runId,
      isRunning: false,
      items: requests
          .map((r) => failItemsWith?.call(r['item_id'] as String) ??
              NativeWorkerItemState(
                itemId: r['item_id'] as String,
                status: 'done',
                progress: 1.0,
                bytesReceived: 100,
                bytesTotal: 100,
              ))
          .toList(),
    );
  }

  @override
  Future<NativeWorkerSnapshot?> getSnapshot() async => snapshotToReturn;

  @override
  Future<void> stop() async {}
}

class _ThrowingWorker extends _FakeNativeWorker {
  int polls = 0;

  @override
  Future<void> start(List<Map<String, dynamic>> requests, {required String runId,
      Map<String, dynamic> settings = const {}}) async {
    startedBatches.add(requests);
    await Future<void>.delayed(const Duration(milliseconds: 20));
    throw StateError('start failed');
  }

  @override
  Future<NativeWorkerSnapshot?> getSnapshot() async {
    polls++;
    return null;
  }
}

class _UnavailableOnce extends _FakeNativeWorker {
  int checks = 0;

  @override
  bool get isAvailable {
    if (++checks == 1) throw StateError('worker check failed');
    return true;
  }
}

class _PausedWorker extends _FakeNativeWorker {
  int pauses = 0;
  int resumes = 0;
  final cancelledItems = <String>[];
  @override
  Future<void> start(List<Map<String, dynamic>> requests, {required String runId,
      Map<String, dynamic> settings = const {}}) async {
    await super.start(requests, runId: runId, settings: settings);
    report(paused: false, running: true);
  }
  void report({required bool paused, required bool running}) {
    final old = snapshotToReturn!;
    snapshotToReturn = NativeWorkerSnapshot(runId: old.runId, isRunning: running,
      isPaused: paused, pauseReason: paused ? 'paused' : null,
      items: old.items.map((i) => NativeWorkerItemState(itemId: i.itemId,
        status: running ? 'queued' : 'done', progress: 0, bytesReceived: 0, bytesTotal: 0)).toList());
  }
  void reportItem(String itemId, String status,
      {bool running = true, String? error, String? errorType}) {
    snapshotToReturn = NativeWorkerSnapshot(runId: snapshotToReturn!.runId,
      isRunning: running, items: [NativeWorkerItemState(itemId: itemId,
        status: status, progress: 0.3, bytesReceived: 30, bytesTotal: 100,
        error: error, errorType: errorType)]);
  }
  @override
  Future<void> cancelItem(String itemId) async { cancelledItems.add(itemId); }
  @override
  Future<void> pause() async { pauses++; }
  @override
  Future<void> resume() async { resumes++; }
}

Future<void> _until(ProviderContainer c, String status) async {
  for (var i = 0; i < 150; i++) {
    if (c.read(downloadQueueProvider).single.status == status) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(c.read(downloadQueueProvider).single.status, status);
}

const _track = Track(id: 'native-track', name: 'Native Song', artists: 'Native Artist');

class _ProgressBridge extends _UnusedBridge {
  final progress = StreamController<List<DownloadProgress>>.broadcast();
  @override
  Stream<List<DownloadProgress>> progressStream() => progress.stream;
}

class _FallbackBridge extends _UnusedBridge {
  final downloads = <String>[];
  @override
  Future<Map<String, dynamic>> downloadByStrategy(
    DownloadRequest request,
  ) async {
    downloads.add(request.trackName);
    return {'success': true};
  }
}

class _VanishingWorker extends _FakeNativeWorker {
  int polls = 0;
  @override
  Future<void> start(
    List<Map<String, dynamic>> requests, {
    required String runId,
    Map<String, dynamic> settings = const {},
  }) async {
    await super.start(requests, runId: runId, settings: settings);
    snapshotToReturn = NativeWorkerSnapshot(
      runId: runId,
      isRunning: true,
      items: requests
          .map(
            (r) => NativeWorkerItemState.fromJson({
              'item_id': r['item_id'],
              'status': r['track_name'] == 'Done'
                  ? 'done'
                  : r['track_name'] == 'Failed'
                  ? 'failed'
                  : 'downloading',
            }),
          )
          .toList(),
    );
  }

  @override
  Future<NativeWorkerSnapshot?> getSnapshot() async =>
      ++polls == 1 ? snapshotToReturn : null;
}

class _LimitedExtensions extends ExtensionsController {
  @override
  Future<List<InstalledExtension>> build() async => [
    InstalledExtension.fromJson({
      'id': 'qobuz',
      'enabled': true,
      'has_download_provider': true,
      'capabilities': {
        'downloadTransfer': {'maxConcurrentDownloads': 1},
      },
    }),
  ];
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  ProviderContainer queueContainer(_FakeNativeWorker worker) {
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('throwing start fails an import once without polling', () async {
    final worker = _ThrowingWorker();
    final c = queueContainer(worker);
    await c.read(downloadQueueProvider.notifier).enqueue(
      Track(id: 'import', name: 'Song', artists: 'Artist', importSource: {'type': 'drive'}),
    );
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final entry = c.read(downloadQueueProvider).single;
    expect(worker.startedBatches, hasLength(1));
    expect(worker.polls, 0);
    expect(entry.status, 'failed');
    expect(entry.error, 'The background download service did not start');
  });

  test('unexpected queue error fails once and permits later enqueue', () async {
    final worker = _UnavailableOnce();
    final c = queueContainer(worker);
    final queue = c.read(downloadQueueProvider.notifier);
    await queue.enqueue(Track(id: 'first', name: 'First', artists: 'Artist'));
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(worker.checks, 1);
    expect(c.read(downloadQueueProvider).single.status, 'failed');
    expect(c.read(downloadQueueProvider).single.error, contains('worker check failed'));
    await queue.enqueue(Track(id: 'next', name: 'Next', artists: 'Artist'));
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(worker.startedBatches, hasLength(1));
    expect(c.read(downloadQueueProvider).firstWhere((e) => e.track.id == 'next').status, 'done');
  });

  test('native playlist target and completion history retain playlist name without automatic M3U', () async {
    sqfliteFfiInit();
    final root = await Directory.systemTemp.createTemp('playlist_native_');
    final db = HistoryDatabase(path: '${root.path}/history.db', factory: databaseFactoryFfi);
    SharedPreferences.setMockInitialValues({'create_playlist_folder': true});
    final file = File('${root.path}/Mix/Native Artist/Native Song.flac');
    await file.parent.create(recursive: true);
    await file.writeAsString('audio');
    final worker = _FakeNativeWorker()
      ..failItemsWith = (id) => NativeWorkerItemState.fromJson({
        'item_id': id, 'status': 'done', 'resolved_service': 'qobuz', 'file_path': file.path,
      });
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value(root.path)),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
      historyDatabaseProvider.overrideWith((ref) async => db),
    ]);
    try {
      await c.read(downloadQueueProvider.notifier).enqueue(_track, playlistName: 'Mix');
      for (var i = 0; i < 100 && (await db.list()).isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 25));
      }
      expect(jsonDecode(worker.startedBatches.single.single['request_json'] as String)['output_dir'], '${root.path}/Mix/Native Artist');
      expect((await db.list()).single.playlistName, 'Mix');
      expect((await db.list()).single.filePath, file.path);
      expect(await root.list(recursive: true).any((f) => f.path.endsWith('.m3u8')), false);
    } finally {
      c.dispose();
      await db.close();
      await root.delete(recursive: true);
    }
  });

  test('provider transfer limit follows upstream defaults and bounds', () {
    for (final sample in {null: 3, '1': 3, -1: 1, 1: 1, 2: 2, 10: 3}.entries) {
      final extension = InstalledExtension.fromJson({
        'capabilities': {'downloadTransfer': {'maxConcurrentDownloads': sample.key}},
      });
      expect(extension.maxConcurrentDownloads, sample.value);
    }
    expect(InstalledExtension.fromJson({}).maxConcurrentDownloads, 3);
  });

  test(
    'lost native snapshot falls back only unfinished items',
    () async {
      final worker = _VanishingWorker();
      final bridge = _FallbackBridge();
      final c = ProviderContainer(
        overrides: [
          backendBridgeProvider.overrideWithValue(bridge),
          downloadDirPathProvider.overrideWithValue(
            Future.value('/fake/downloads'),
          ),
          nativeDownloadWorkerProvider.overrideWithValue(worker),
        ],
      );
      addTearDown(c.dispose);
      final q = c.read(downloadQueueProvider.notifier);
      await q.pause();
      for (final name in ['Done', 'Failed', 'Unfinished']) {
        await q.enqueue(Track(id: name, name: name, artists: 'Artist'));
      }
      await q.resume();
      await Future<void>.delayed(const Duration(seconds: 33));
      expect(bridge.downloads, ['Unfinished']);
      expect(
        c
            .read(downloadQueueProvider)
            .firstWhere((e) => e.track.name == 'Failed')
            .status,
        'failed',
      );
    },
    timeout: const Timeout(Duration(seconds: 45)),
  );

  for (final foreground in [false, true]) {
    test(
      'stopped native run requeues until ${foreground ? 'foreground' : 'resume'}',
      () async {
        final worker = _PausedWorker();
        final bridge = _ProgressBridge();
        addTearDown(bridge.progress.close);
        final c = ProviderContainer(
          overrides: [
            backendBridgeProvider.overrideWithValue(bridge),
            downloadDirPathProvider.overrideWithValue(
              Future.value('/fake/downloads'),
            ),
            nativeDownloadWorkerProvider.overrideWithValue(worker),
          ],
        );
        addTearDown(c.dispose);
        final subscription = c.listen(downloadQueueProvider, (_, _) {});
        addTearDown(subscription.close);
        final q = c.read(downloadQueueProvider.notifier);
        await q.enqueue(_track);
        await Future<void>.delayed(const Duration(milliseconds: 200));
        final old = worker.snapshotToReturn!;
        worker.snapshotToReturn = NativeWorkerSnapshot(
          runId: old.runId,
          isRunning: false,
          items: old.items,
        ); // queued, as published by native stop/timeout
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(c.read(downloadQueueProvider).single.status, 'queued');
        expect(worker.startedBatches, hasLength(1));
        bridge.progress.add([
          DownloadProgress(
            itemId: old.items.single.itemId,
            status: 'downloading',
            progress: 0.5,
            bytesReceived: 50,
          ),
        ]);
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(c.read(downloadQueueProvider).single.status, 'queued');
        if (foreground) {
          TestWidgetsFlutterBinding.ensureInitialized()
              .handleAppLifecycleStateChanged(AppLifecycleState.paused);
          TestWidgetsFlutterBinding.ensureInitialized()
              .handleAppLifecycleStateChanged(AppLifecycleState.hidden);
          TestWidgetsFlutterBinding.ensureInitialized()
              .handleAppLifecycleStateChanged(AppLifecycleState.inactive);
          TestWidgetsFlutterBinding.ensureInitialized()
              .handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        } else {
          await q.resume();
        }
        await Future<void>.delayed(const Duration(milliseconds: 100));
        expect(worker.startedBatches, hasLength(2));
        worker.report(paused: false, running: false);
        await Future<void>.delayed(const Duration(milliseconds: 600));
      },
    );
  }

  test('native request carries provider concurrency from manifest', () async {
    final worker = _FakeNativeWorker();
    final c = ProviderContainer(
      overrides: [
        backendBridgeProvider.overrideWithValue(_UnusedBridge()),
        downloadDirPathProvider.overrideWithValue(
          Future.value('/fake/downloads'),
        ),
        nativeDownloadWorkerProvider.overrideWithValue(worker),
        extensionsProvider.overrideWith(_LimitedExtensions.new),
      ],
    );
    addTearDown(c.dispose);
    await c.read(extensionsProvider.future);
    await c
        .read(downloadQueueProvider.notifier)
        .enqueue(_track, service: 'qobuz');
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final payload = jsonDecode(
      worker.startedBatches.single.single['request_json'] as String,
    );
    expect(payload['network_concurrency_limit'], 1);
  });

  test('removing an active native row sends its ID to the service', () async {
    final worker = _PausedWorker();
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(c.dispose);
    final queue = c.read(downloadQueueProvider.notifier);
    await queue.enqueue(_track);
    for (var i = 0; i < 100 && worker.startedBatches.isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
    final id = c.read(downloadQueueProvider).single.itemId;
    expect(worker.startedBatches.single.single['item_id'], id);
    queue.remove(id);
    expect(worker.cancelledItems, [id]);
    expect(c.read(downloadQueueProvider), isEmpty);
    worker.report(paused: false, running: false);
  });

  group('a cancelled native row', () {
    Future<(ProviderContainer, _PausedWorker, String)> cancelRunning() async {
      final worker = _PausedWorker();
      final c = ProviderContainer(overrides: [
        backendBridgeProvider.overrideWithValue(_UnusedBridge()),
        downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
        nativeDownloadWorkerProvider.overrideWithValue(worker),
      ]);
      addTearDown(c.dispose);
      final queue = c.read(downloadQueueProvider.notifier);
      await queue.enqueue(_track);
      for (var i = 0; i < 100 && worker.startedBatches.isEmpty; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      final id = c.read(downloadQueueProvider).single.itemId;
      worker.reportItem(id, 'downloading');
      await _until(c, 'downloading');
      queue.cancel(id);
      return (c, worker, id);
    }

    test('is cancelled at once, through the service, and is not a failure', () async {
      final (c, worker, id) = await cancelRunning();
      expect(c.read(downloadQueueProvider).single.status, 'cancelled');
      expect(c.read(downloadQueueProvider.notifier).stateForTrack(_track.id),
          TrackDownloadState.idle);
      // The service also stops link imports, which the engine knows nothing of.
      expect(worker.cancelledItems, [id]);

      worker.reportItem(id, 'downloading', running: true);
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(c.read(downloadQueueProvider).single.status, 'cancelled');

      worker.reportItem(id, 'failed', running: false,
          error: 'download cancelled', errorType: 'cancelled');
      await Future<void>.delayed(const Duration(milliseconds: 700));
      expect(c.read(downloadQueueProvider).single.status, 'cancelled');
    });

    test('that had already finished is shown as downloaded', () async {
      final (c, worker, id) = await cancelRunning();
      worker.reportItem(id, 'done', running: false);
      await _until(c, 'done');
    });

    test('can be downloaded again but is left out of "retry all failed"', () async {
      final (c, worker, id) = await cancelRunning();
      worker.reportItem(id, 'failed', running: false,
          error: 'download cancelled', errorType: 'cancelled');
      final queue = c.read(downloadQueueProvider.notifier);
      queue.retryAllFailed();
      expect(c.read(downloadQueueProvider).single.itemId, id);
      queue.retry(id);
      final again = c.read(downloadQueueProvider).single;
      expect(again.itemId, isNot(id));
      expect(again.status, 'queued');
    });
  });

  test('a cancellation reported by the engine alone is not a failure', () async {
    final worker = _FakeNativeWorker()
      ..failItemsWith = (id) => NativeWorkerItemState(
            itemId: id, status: 'failed', progress: 0, bytesReceived: 0,
            bytesTotal: 0, error: 'download cancelled', errorType: 'cancelled');
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(c.dispose);
    await c.read(downloadQueueProvider.notifier).enqueue(_track);
    await _until(c, 'cancelled');
  });

  test('local pause and resume survive stale snapshots until native acknowledges', () async {
    final worker = _PausedWorker();
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(c.dispose);
    final q = c.read(downloadQueueProvider.notifier);
    await q.enqueue(_track);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    await q.pause();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(worker.pauses, 1);
    expect(c.read(queuePauseReasonProvider), 'paused');
    worker.report(paused: true, running: true);
    await Future<void>.delayed(const Duration(milliseconds: 600));
    await q.resume();
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(worker.resumes, 1);
    expect(c.read(queuePauseReasonProvider), isNull);
    worker.report(paused: false, running: false);
    await Future<void>.delayed(const Duration(milliseconds: 600));
  });

  test('first batch loads persisted worker settings before starting', () async {
    SharedPreferences.setMockInitialValues({'simultaneous_downloads': 3, 'download_wifi_only': true});
    final worker = _FakeNativeWorker();
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(c.dispose);
    await c.read(downloadQueueProvider.notifier).enqueue(_track);
    await Future<void>.delayed(const Duration(milliseconds: 700));
    expect(worker.settingsReceived?['concurrent_downloads'], 3);
    expect(worker.settingsReceived?['wifi_only'], true);
  });

  test('native completion logs the resolved service and final path once', () async {
    final log = AppLog();
    final previousPrint = debugPrint;
    debugPrint = (message, {wrapWidth}) {
      if (message != null) log.capturePrint(message);
    };
    addTearDown(() => debugPrint = previousPrint);
    final worker = _FakeNativeWorker()
      ..failItemsWith = (id) => NativeWorkerItemState.fromJson({
        'item_id': id,
        'status': 'done',
        'resolved_service': 'qobuz-web',
        'file_path': '/fake/final.flac',
      });
    final container = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(container.dispose);
    await container.read(downloadQueueProvider.notifier).enqueue(_track);
    List<LogEntry> finished() => [
      for (final e in log.entries)
        if (e.message.contains('/fake/final.flac')) e,
    ];
    // A busy machine can take longer than one poll of the worker.
    for (var i = 0; i < 50 && finished().isEmpty; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    // Long enough for a second, unwanted line to appear.
    await Future<void>.delayed(const Duration(milliseconds: 700));

    final success = finished();
    expect(success, hasLength(1));
    expect(success.single.level, LogLevel.info);
    expect(success.single.message, contains('qobuz-web'));
  });

  test('native worker request includes a recovered track cover', () async {
    final bridge = _CoverBridge();
    final worker = _FakeNativeWorker();
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(bridge),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(c.dispose);
    await c.read(downloadQueueProvider.notifier).enqueue(const Track(
      id: 'tidal:17', name: 'Song', artists: 'Artist', isrc: 'USAB12300001',
      ));
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final request = worker.startedBatches.single.single;
    final payload = jsonDecode(request['request_json'] as String) as Map<String, dynamic>;
    expect(bridge.calls, [('tidal', 'track', '17')]);
    expect(payload['cover_url'], 'https://example.com/track.jpg');
  });

  test('enqueue hands the item to the native worker when available', () async {
    final nativeWorker = _FakeNativeWorker();
    final container = ProviderContainer(
      overrides: [
        backendBridgeProvider.overrideWithValue(_UnusedBridge()),
        downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
        nativeDownloadWorkerProvider.overrideWithValue(nativeWorker),
      ],
    );
    addTearDown(container.dispose);

    await container.read(downloadQueueProvider.notifier).enqueue(Track.fromJson({
      'id': 'native-track', 'name': 'Native Song', 'artists': 'Native Artist',
      'album_name': 'Album', 'track_number': 1, 'disc_number': 2, 'total_discs': 2,
      'explicit': true, 'upc': '00123', 'album_type': 'album',
      'deezer_id': '42', 'playlistPosition': 3,
    }));
    await Future<void>.delayed(const Duration(milliseconds: 700));

    expect(nativeWorker.startedBatches, hasLength(1));
    final request = nativeWorker.startedBatches.first.single;
    expect(request['track_name'], 'Native Song');
    expect(request['artist_name'], 'Native Artist');
    final payload = jsonDecode(request['request_json'] as String) as Map<String, dynamic>;
    expect(payload['output_dir'], '/fake/downloads/Native Artist/Album');
    expect(payload['network_concurrency_limit'], 3);
    expect(payload['filename_format'], '{disc}-{track}. {title}');
    expect(payload['disc_number'], 2);
    expect(payload['explicit'], true);
    expect(payload['upc'], '00123');
    expect(payload['album_type'], 'album');
    expect(payload['deezer_id'], '42');
    expect(payload['playlist_position'], 3);
    expect(payload['cover_max_dimension'], 0);
    expect(payload['artist_tag_mode'], 'joined');
    expect(payload.containsKey('metadata_separators'), false);
    expect(payload.containsKey('album_folder_template'), false);

    final state = container.read(downloadQueueProvider);
    expect(state.first.status, 'done');
    expect(state.first.progress, 1.0);
  });

  test('cold start uses saved templates and tags in the first request', () async {
    SharedPreferences.setMockInitialValues({
      'filename_template': '{title} - {artist}',
      'album_folder_template': '{album} ({year})',
      'artist_tag_mode': 'primary',
      'metadata_separators': '{"genre":" / "}',
      'excluded_download_tags': ['genre', 'isrc'],
      'embed_metadata': false,
      'embed_cover': false,
      'embed_lyrics': false,
      'auto_fallback': false,
      'simultaneous_downloads': 2,
    });
    final worker = _FakeNativeWorker();
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(c.dispose);
    await c.read(downloadQueueProvider.notifier).enqueue(const Track(
      id: 'cold', name: 'Song', artists: 'Artist', albumName: 'Album',
      releaseDate: '2026-11-07'));
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final json = jsonDecode(worker.startedBatches.single.single['request_json'] as String);
    expect(json['output_dir'], '/fake/downloads/Album (2026)');
    expect(json['filename_format'], '{title} - {artist}');
    expect(json['artist_tag_mode'], 'primary');
    expect(json['metadata_separators']['genre'], ' / ');
    expect(json['excluded_download_tags'], ['genre', 'isrc']);
    expect(json['embed_metadata'], false);
    expect(json['embed_max_quality_cover'], false);
    expect(json['embed_lyrics'], false);
    expect(json['use_fallback'], false);
    expect(worker.settingsReceived!['concurrent_downloads'], 2);
  });

  test('native payload uses custom templates and tagging preferences', () async {
    final worker = _FakeNativeWorker();
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(_UnusedBridge()),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
    ]);
    addTearDown(c.dispose);
    await c.read(filenameTemplateProvider.notifier).set('{title} - {artist}');
    await c.read(albumFolderTemplateProvider.notifier).set('{album} ({year})');
    await c.read(artistTagModeProvider.notifier).set('primary');
    await c.read(metadataSeparatorsProvider.notifier).setField('genre', ' / ');
    await c.read(downloadQueueProvider.notifier).enqueue(const Track(
      id: 'custom', name: 'Song', artists: 'Artist', albumName: 'Album',
      releaseDate: '2026-11-07', discNumber: 2, totalDiscs: 2));
    await Future<void>.delayed(const Duration(milliseconds: 700));
    final json = jsonDecode(worker.startedBatches.single.single['request_json'] as String);
    expect(json['output_dir'], '/fake/downloads/Album (2026)');
    expect(json['filename_format'], '{disc}-{title} - {artist}');
    expect(json['artist_tag_mode'], 'primary');
    expect(json['metadata_separators']['genre'], ' / ');
    expect(json.containsKey('album_folder_template'), false);
  });

  test('NativeWorkerItemState.fromJson parses the verification service', () {
    final item = NativeWorkerItemState.fromJson({
      'item_id': 'dl_1',
      'status': 'failed',
      'progress': 0.0,
      'bytes_received': 0,
      'bytes_total': 0,
      'error': 'Download failed: VERIFY_REQUIRED',
      'service': 'qobuz-web',
    });
    expect(item.service, 'qobuz-web');
  });

  test('failed native item propagates verification service to the entry',
      () async {
    final nativeWorker = _FakeNativeWorker()
      ..failItemsWith = (itemId) => NativeWorkerItemState(
            itemId: itemId,
            status: 'failed',
            progress: 0,
            bytesReceived: 0,
            bytesTotal: 0,
            error: 'Download failed: VERIFY_REQUIRED',
            service: 'qobuz-web',
          );
    final container = ProviderContainer(
      overrides: [
        backendBridgeProvider.overrideWithValue(_UnusedBridge()),
        downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
        nativeDownloadWorkerProvider.overrideWithValue(nativeWorker),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(downloadQueueProvider.notifier)
        .enqueue(_track, service: 'amazon');
    await Future<void>.delayed(const Duration(milliseconds: 700));

    final entry = container.read(downloadQueueProvider).first;
    expect(entry.status, 'failed');
    expect(entry.service, 'amazon');
    expect(entry.verificationService, 'qobuz-web');
  });

  test('done native item propagates resolved service to the entry', () async {
    final nativeWorker = _FakeNativeWorker()
      ..failItemsWith = (itemId) => NativeWorkerItemState(
            itemId: itemId,
            status: 'done',
            progress: 1.0,
            bytesReceived: 100,
            bytesTotal: 100,
            resolvedService: 'qobuz',
          );
    final container = ProviderContainer(
      overrides: [
        backendBridgeProvider.overrideWithValue(_UnusedBridge()),
        downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
        nativeDownloadWorkerProvider.overrideWithValue(nativeWorker),
      ],
    );
    addTearDown(container.dispose);

    await container
        .read(downloadQueueProvider.notifier)
        .enqueue(_track, service: 'amazon');
    await Future<void>.delayed(const Duration(milliseconds: 700));

    final entry = container.read(downloadQueueProvider).first;
    expect(entry.status, 'done');
    expect(entry.resolvedService, 'qobuz');
  });
}
