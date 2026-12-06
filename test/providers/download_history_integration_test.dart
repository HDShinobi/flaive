import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lossless_music_download/models/download_progress.dart';
import 'package:lossless_music_download/models/download_request.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/download_dir_provider.dart';
import 'package:lossless_music_download/providers/download_options_provider.dart';
import 'package:lossless_music_download/providers/download_history_provider.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/providers/library_provider.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/services/history_database.dart';
import 'package:lossless_music_download/services/native_download_worker.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

const song = Track(
  id: 'qobuz:42',
  source: 'qobuz',
  name: 'Song',
  artists: 'Artist',
);

class CountingHistoryDatabase extends HistoryDatabase {
  int prechecks = 0;
  Completer<void>? relocateGate;
  final relocateEntered = Completer<void>();
  @override
  Future<int> relocate(String root, {int limit = 128, Iterable<LibraryEntry> scannedEntries = const []}) async {
    if (!relocateEntered.isCompleted) relocateEntered.complete();
    await relocateGate?.future;
    return super.relocate(root, scannedEntries: scannedEntries);
  }
  CountingHistoryDatabase({required super.path, super.factory});
  @override
  Future<List<HistoryEntry?>> findBatch(
    List<Track> tracks, {
    bool strict = false,
    List<String>? directories,
  }) {
    prechecks++;
    return super.findBatch(tracks, strict: strict, directories: directories);
  }
}

class SilentWorker extends Worker {
  SilentWorker(super.path);
  @override
  Future<NativeWorkerSnapshot?> getSnapshot() async => null;
}

class Bridge extends BackendBridge {
  Map<String, dynamic> result = {};
  int downloads = 0;
  DownloadRequest? lastRequest;
  Completer<Map<String, dynamic>>? pending;
  String? indexedPath;
  List<Map<String, dynamic>> scan = [];
  int scans = 0;
  @override
  Future<Map<String, dynamic>> checkDuplicate(
    String outputDir,
    String isrc,
  ) async => {
    'exists': indexedPath != null,
    if (indexedPath != null) 'filepath': indexedPath,
  };
  @override
  Future<void> setLibraryCoverCacheDir(String path) async {}
  @override
  Future<List<({String path, String message})>> getLibraryScanFailures() async => [];

  @override
  Future<List<Map<String, dynamic>>> scanLibraryFolder(String path) async {
    scans++;
    return scan;
  }

  final progress = StreamController<List<DownloadProgress>>.broadcast();
  @override
  Stream<List<DownloadProgress>> progressStream() => progress.stream;
  @override
  Future<void> setDownloadDirectory(String path) async {}
  @override
  Future<void> allowDownloadDir(String path) async {}
  @override
  Future<List<String>> getDownloadPriority() async => [];
  @override
  Future<Map<String, dynamic>> downloadByStrategy(DownloadRequest req) async {
    downloads++;
    lastRequest = req;
    return pending == null ? result : await pending!.future;
  }
}

class Worker extends NativeDownloadWorker {
  final String path;
  String? run;
  String? item;
  bool withPath = false;
  bool alreadyExists = false;
  bool replacedFakeHiRes = false;
  String? error;
  String? errorType;
  int? providersTried;
  int starts = 0;
  Map<String, dynamic>? lastRequest;
  Worker(this.path);
  @override
  bool get isAvailable => true;
  @override
  Future<void> start(
    List<Map<String, dynamic>> requests, {
    required String runId,
    Map<String, dynamic> settings = const {},
  }) async {
    starts++;
    lastRequest =
        jsonDecode(requests.single['request_json'] as String)
            as Map<String, dynamic>;
    run = runId;
    item = requests.single['item_id'] as String;
  }

  @override
  Future<NativeWorkerSnapshot?> getSnapshot() async => NativeWorkerSnapshot(
    runId: run!,
    isRunning: !withPath,
    items: [
      NativeWorkerItemState.fromJson({
        'item_id': item!,
        'status': error == null ? 'done' : 'failed',
        'error': error,
        'error_type': errorType,
        'providers_tried': providersTried,
        if (error != null) 'service': 'tidal',
        'progress': 1,
        'bytes_received': 5,
        'bytes_total': 5,
        'file_path': withPath ? path : null,
        'resolved_service': 'tidal',
        'already_exists': alreadyExists,
        'replaced_fake_hires': replacedFakeHiRes,
      }),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  late Directory dir;
  late CountingHistoryDatabase db;
  late Bridge bridge;
  late ProviderContainer container;
  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 250));
  Future<void> waitFor(FutureOr<bool> Function() condition, {int seconds = 5}) async {
    final deadline = DateTime.now().add(Duration(seconds: seconds));
    while (!await condition()) {
      if (DateTime.now().isAfter(deadline)) {
        fail('Timed out waiting for queue/history');
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
  }

  ProviderContainer setup({Worker? worker}) => ProviderContainer(
    overrides: [
      historyDatabaseProvider.overrideWith((ref) async => db),
      libraryCoverCacheDirProvider.overrideWithValue(Future.value(dir.path)),
      backendBridgeProvider.overrideWithValue(bridge),
      downloadDirPathProvider.overrideWithValue(Future.value(dir.path)),
      if (worker != null)
        nativeDownloadWorkerProvider.overrideWithValue(worker),
    ],
  );
  test('native fake hi-res replacement records CD quality and keeps queue intent', () async {
    final path = '${dir.path}/song.flac';
    await File(path).writeAsString('CD audio');
    final worker = Worker(path)..withPath = true..replacedFakeHiRes = true;
    container = setup(worker: worker);
    await container.read(redownloadFakeHiResProvider.notifier).set(true);
    await container.read(downloadQueueProvider.notifier).enqueue(song, quality: 'hires');
    await waitFor(() async => (await db.list()).isNotEmpty);
    final entry = container.read(downloadQueueProvider).single;
    expect(entry.replacedFakeHiRes, true);
    expect(entry.quality, 'hires');
    expect(entry.copyWith(progress: 1).replacedFakeHiRes, true);
    expect((await db.list()).single.quality, 'cd');
    expect(worker.lastRequest?['redownload_fake_hires'], true);
    expect(worker.lastRequest?['download_root'], dir.path);
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'embed_metadata': false,
      'embed_lyrics': false,
      'embed_cover': false,
    });
    dir = await Directory.systemTemp.createTemp('history_queue_');
    db = CountingHistoryDatabase(
      path: '${dir.path}/history.db',
      factory: databaseFactoryFfi,
    );
    bridge = Bridge();
  });
  tearDown(() async {
    container.dispose();
    await bridge.progress.close();
    await db.close();
    await dir.delete(recursive: true);
  });
  test('library renders before history relocation and first backfill finish', () async {
    final file = await File('${dir.path}/render.flac').writeAsString('audio');
    bridge.scan = [{'filePath': file.path}];
    db.relocateGate = Completer<void>();
    container = setup();
    final loaded = container.read(libraryProvider.future);
    await db.relocateEntered.future;
    try {
      expect((await loaded.timeout(const Duration(seconds: 1))).single.path, file.path);
      expect(await db.list(), isEmpty);
    } finally { db.relocateGate!.complete(); }
    await waitFor(() async => (await db.list()).isNotEmpty);
  });
  for (final mode in ['precheck', 'indexed', 'native']) {
    test('alreadyInLibrary $mode preserves original history identity and date', () async {
      final file = await File('${dir.path}/owned.flac').writeAsString('audio');
      final original = HistoryEntry(id: 'original', track: mode == 'precheck' ? song :
        const Track(id: 'different', name: 'Different', artists: 'Other'),
        service: 'original-provider', filePath: file.path, downloadedAt: DateTime(2020));

      final worker = Worker(file.path)..withPath = true..alreadyExists = true;
      container = setup(worker: worker);
      final queue = container.read(downloadQueueProvider.notifier);
      await queue.pause();
      await queue.enqueue(mode == 'indexed'
        ? const Track(id: 'indexed', name: 'Song', artists: 'Artist', isrc: 'USABC1234567') : song);
      await db.upsert(original);
      if (mode == 'indexed') bridge.indexedPath = file.path;
      await queue.resume();
      await waitFor(() => container.read(downloadQueueProvider).single.status == 'done');
      await settle();
      final row = (await db.list()).single;
      expect(row.id, original.id);
      expect(row.track.id, original.track.id);
      expect(row.downloadedAt, original.downloadedAt);
      expect(row.service, original.service);
    });
  }
  test('library scan hides all re-enrich temps and removes only stale orphans', () async {
    await File('${dir.path}/old.flac').writeAsString('original');
    await File('${dir.path}/new.mp3').writeAsString('original');
    final stale = await File('${dir.path}/old.flac.reenrich-1762531200000000.flac').writeAsString('old');
    final unscanned = await File('${dir.path}/old.flac.reenrich-1762531200000001.flac').writeAsString('unscanned');
    await unscanned.setLastModified(DateTime(2020));
    final fresh = await File('${dir.path}/new.mp3.reenrich-1762531200000000.mp3').writeAsString('new');
    final song = await File('${dir.path}/song.flac').writeAsString('audio');
    await stale.setLastModified(DateTime.now().subtract(const Duration(minutes: 10)));
    bridge.scan = [for (final f in [stale, fresh, song]) {'filePath': f.path}];
    container = setup();
    final entries = await container.read(libraryProvider.future);
    expect(entries.map((e) => e.path), [song.path]);
    expect(await stale.exists(), isFalse);
    expect(await unscanned.exists(), isTrue);
    expect(await fresh.exists(), isTrue);
    await waitFor(() async => (await db.list()).isNotEmpty);
    expect((await db.list()).map((e) => e.filePath), [song.path]);
  });

  test('library load replays a moved audio intent before scan admission', () async {
    final source = '${dir.path}/old.flac';
    final target = await File('${dir.path}/new.flac').writeAsString('audio');
    await db.upsert(HistoryEntry(id: 'recover', track: song, service: 'qobuz',
        filePath: source, fileSize: 5, downloadedAt: DateTime(2026)));
    await (await db.database).insert('history_meta', {
      'key': 'reorganize:recover',
      'value': jsonEncode({'root': dir.path, 'id': 'recover',
        'parts': [{'source': source, 'target': target.path, 'size': 5,
          'shared': false}]}),
    });
    bridge.scan = [{'filePath': target.path}];
    container = setup();
    await container.read(libraryProvider.future);
    final rows = await db.list();
    expect(rows, hasLength(1));
    expect(rows.single.id, 'recover');
    expect(rows.single.filePath, target.path);
  });

  test('native failure reaches the queue with the attempted source count', () async {
    final worker = Worker('${dir.path}/none.flac')
      ..withPath = true
      ..error = 'No match'
      ..errorType = 'not_found'
      ..providersTried = 1;
    container = setup(worker: worker);
    await container.read(downloadQueueProvider.notifier).enqueue(song);
    await waitFor(() => container.read(downloadQueueProvider).single.status == 'failed');
    final entry = container.read(downloadQueueProvider).single;
    expect(entry.errorType, 'not_found');
    expect(entry.providersTried, 1);
    expect(entry.verificationService, 'tidal');
  });

  for (final native in [false, true]) {
    test('restores ${native ? 'native' : 'Dart'} failures and removes them on retry or clear', () async {
      const track = Track(id: 'qobuz:42', name: 'Song', artists: 'Artist',
        albumName: 'Album', discNumber: 2, playlistPosition: 4);
      final worker = Worker('${dir.path}/none.flac')
        ..withPath = true
        ..error = 'No match'
        ..errorType = 'not_found'
        ..providersTried = 3;
      bridge.result = {'success': false, 'error': 'No match', 'error_type': 'not_found',
        'providers_tried': 3, 'service': 'tidal'};
      container = setup(worker: native ? worker : null);
      await container.read(downloadQueueProvider.notifier).enqueue(track,
        service: 'qobuz', quality: 'cd', playlistName: 'Mix');
      final prefs = await SharedPreferences.getInstance();
      const key = 'failed_download_queue';
      await waitFor(() => prefs.getStringList(key)?.length == 1);
      final saved = prefs.getStringList(key)!;
      final failedId = container.read(downloadQueueProvider).single.itemId;
      container.dispose();

      container = setup(worker: native ? worker : null);
      await waitFor(() => container.read(downloadQueueProvider).isNotEmpty);
      final restored = container.read(downloadQueueProvider).single;
      expect(restored.itemId, failedId);
      expect(restored.status, 'failed');
      expect(restored.track.toJson(), track.toJson());
      expect(restored.service, 'qobuz');
      expect(restored.quality, 'cd');
      expect(restored.playlistName, 'Mix');
      expect(restored.error, 'No match');
      expect(restored.errorType, 'not_found');
      expect(restored.providersTried, 3);
      expect(restored.verificationService, 'tidal');
      expect(native ? worker.starts : bridge.downloads, 1);
      final queue = container.read(downloadQueueProvider.notifier);
      await queue.pause();
      queue.retry(restored.itemId);
      expect(container.read(downloadQueueProvider).single.status, 'queued');
      await waitFor(() => prefs.getStringList(key)?.isEmpty == true);
      container.dispose();

      await prefs.setStringList(key, saved);
      container = setup();
      await waitFor(() => container.read(downloadQueueProvider).isNotEmpty);
      container.read(downloadQueueProvider.notifier).remove(failedId);
      await waitFor(() => prefs.getStringList(key)?.isEmpty == true);
      expect(container.read(downloadQueueProvider), isEmpty);
    });
  }

  test('startup discards a saved failure already completed by the native worker', () async {
    const key = 'failed_download_queue';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(key, [
      jsonEncode({'item_id': 'finished', 'track': song.toJson(), 'error': 'stale error'}),
    ]);
    final worker = Worker('${dir.path}/done.flac')
      ..withPath = true
      ..run = 'previous'
      ..item = 'finished';
    container = setup(worker: worker);
    expect(container.read(downloadQueueProvider), isEmpty);
    await waitFor(() => prefs.getStringList(key)?.isEmpty == true);
    expect(container.read(downloadQueueProvider), isEmpty);
    expect(worker.starts, 0);
  });

  for (final native in [false, true]) {
    test('album cover intent reaches the ${native ? 'native' : 'Dart'} request', () async {
      final folder = await Directory('${dir.path}/Artist/Album').create(recursive: true);
      final audio = await File('${folder.path}/song.flac').writeAsString('audio');
      final worker = Worker(audio.path)..withPath = true;
      bridge.result = {'success': true, 'file_path': audio.path,
        'cover_url': 'https://example.com/art.jpg'};
      container = setup(worker: native ? worker : null);
      final setting = container.read(saveFolderCoverProvider.notifier);
      await setting.ready;
      await setting.set(true);
      final queue = container.read(downloadQueueProvider.notifier);
      const track = Track(id: 'qobuz:cover', name: 'Song', artists: 'Artist', albumName: 'Album');
      var requests = 0;
      await http.runWithClient(() async {
        await queue.enqueue(track);
        await waitFor(() => container.read(downloadQueueProvider).single.status == 'done');
      }, () => MockClient((request) async {
        requests++;
        expect(request.url.path, '/art.jpg');
        return http.Response('cover', 200, headers: {'content-type': 'image/png'});
      }));
      final request = native ? worker.lastRequest : bridge.lastRequest?.toJson();
      expect(request?['save_folder_cover'], isTrue);
      if (!native) {
        expect(requests, 1);
        expect(await File('${folder.path}/folder.png').readAsString(), 'cover');
        expect(await folder.list().length, 2);
      }
    });
  }

  test('native startup fallback reuses history admission', () async {
    bridge.result = {'success': true};
    container = setup(worker: SilentWorker('${dir.path}/new.flac'));
    await container.read(downloadQueueProvider.notifier).enqueue(song);
    await waitFor(() => bridge.downloads == 1, seconds: 40);
    expect(db.prechecks, 1); // Native preflight only; fallback reuses admission.
  }, timeout: const Timeout(Duration(seconds: 45)));

  test(
    'Dart fallback records final result path and existing-file outcomes',
    () async {
      final file = await File('${dir.path}/final.flac').writeAsString('audio');
      bridge.result = {
        'success': true,
        'file_path': file.path,
        'service': 'tidal',
      };
      container = setup();
      final queue = container.read(downloadQueueProvider.notifier);
      await queue.enqueue(song, quality: 'FLAC');
      await waitFor(() async => (await db.list()).isNotEmpty);
      expect((await db.list()).single.filePath, file.path);
      expect((await db.list()).single.service, 'tidal');
      await db.remove((await db.list()).single.id);
      bridge.result = {
        'success': false,
        'error': 'resolve album folder: open ${file.path}: file exists',
      };
      await queue.enqueue(song);
      await waitFor(() async => (await db.list()).isNotEmpty);
      expect((await db.list()).single.filePath, file.path);
      expect(
        container.read(downloadQueueProvider).first.alreadyInLibrary,
        isTrue,
      );
    },
  );
  test('native success already_exists marks duplicate and records history once', () async {
    final file = await File('${dir.path}/existing.flac').writeAsString('audio');
    final worker = Worker(file.path)..withPath = true..alreadyExists = true;
    container = setup(worker: worker);
    await container.read(downloadQueueProvider.notifier).enqueue(song);
    await waitFor(() async => (await db.list()).isNotEmpty);
    final entry = container.read(downloadQueueProvider).single;
    expect(entry.status, 'done');
    expect(entry.alreadyInLibrary, isTrue);
    expect(entry.filePath, file.path);
    expect(entry.error, isNull);
    expect((await db.list()).single.filePath, file.path);
    expect((await db.list()).single.service, 'tidal');
    await settle();
    expect(await db.list(), hasLength(1));
    expect(bridge.downloads, 0);
    expect(await file.readAsString(), 'audio');
  });
  test(
    'native completion without path waits and records the later final snapshot once',
    () async {
      final file = await File('${dir.path}/native.flac').writeAsString('audio');
      final worker = Worker(file.path);
      container = setup(worker: worker);
      await container.read(downloadQueueProvider.notifier).enqueue(song);
      await waitFor(
        () => container.read(downloadQueueProvider).single.status == 'done',
      );
      expect(await db.list(), isEmpty);
      expect(container.read(downloadQueueProvider).single.status, 'done');
      worker.withPath = true;
      await waitFor(() async => (await db.list()).isNotEmpty);
      final row = (await db.list()).single;
      expect(row.filePath, file.path);
      expect(row.service, 'tidal');
      expect(row.fileSize, 5);
      expect(bridge.downloads, 0);
    },
  );
  test(
    'native late path is recorded after the completed queue row is cleared',
    () async {
      final file = await File('${dir.path}/late.flac').writeAsString('audio');
      final worker = Worker(file.path);
      container = setup(worker: worker);
      final queue = container.read(downloadQueueProvider.notifier);
      await queue.enqueue(song);
      await waitFor(
        () => container.read(downloadQueueProvider).single.status == 'done',
      );
      queue.clearCompleted();
      expect(container.read(downloadQueueProvider), isEmpty);
      worker.withPath = true;
      await waitFor(() async => (await db.list()).isNotEmpty);
      expect((await db.list()).single.filePath, file.path);
    },
  );
  test(
    'Dart late result is recorded after progress completion is cleared',
    () async {
      final file = await File(
        '${dir.path}/late-dart.flac',
      ).writeAsString('audio');
      bridge.pending = Completer();
      container = setup();
      container.listen(downloadQueueProvider, (_, _) {});
      final queue = container.read(downloadQueueProvider.notifier);
      await queue.enqueue(song);
      await waitFor(() => bridge.downloads == 1);
      final id = container.read(downloadQueueProvider).single.itemId;
      bridge.progress.add([
        DownloadProgress(
          itemId: id,
          status: 'completed',
          progress: 1,
          bytesReceived: 5,
        ),
      ]);
      await waitFor(
        () => container.read(downloadQueueProvider).single.status == 'done',
      );
      queue.clearCompleted();
      expect(container.read(downloadQueueProvider), isEmpty);
      bridge.pending!.complete({
        'success': true,
        'file_path': file.path,
        'service': 'tidal',
      });
      await waitFor(() async => (await db.list()).isNotEmpty);
      expect((await db.list()).single.filePath, file.path);
    },
  );
  test(
    'native IndexCache skip records the existing path without starting worker',
    () async {
      final file = await File(
        '${dir.path}/indexed.flac',
      ).writeAsString('audio');
      final worker = Worker(file.path)..withPath = true;
      container = setup(worker: worker);
      final queue = container.read(downloadQueueProvider.notifier);
      await queue.pause();
      await queue.enqueue(
            const Track(
              id: 'indexed',
              name: 'Song',
              artists: 'Artist',
              isrc: 'USABC1234567',
            ),
          );
      bridge.indexedPath = file.path;
      await queue.resume();
      await waitFor(() async => (await db.list()).isNotEmpty);
      expect(worker.starts, 0);
      expect((await db.list()).single.filePath, file.path);
      expect(
        container.read(downloadQueueProvider).single.alreadyInLibrary,
        isTrue,
      );
    },
  );
  test('native engine file-exists error upserts history', () async {
    final file = await File(
      '${dir.path}/collision.flac',
    ).writeAsString('audio');
    final worker = Worker(file.path)
      ..withPath = true
      ..error = 'resolve album folder: open ${file.path}: file exists';
    container = setup(worker: worker);
    await container.read(downloadQueueProvider.notifier).enqueue(song);
    await waitFor(() async => (await db.list()).isNotEmpty);
    expect((await db.list()).single.filePath, file.path);
    expect(
      container.read(downloadQueueProvider).single.alreadyInLibrary,
      isTrue,
    );
  });
  test(
    'library scan backfills old files once and repairs moved history before seeding',
    () async {
      final file = await File('${dir.path}/old.flac').writeAsString('audio');
      bridge.scan = [
        {
          'filePath': file.path,
          'trackName': 'Song',
          'artistName': 'Artist',
          'albumName': 'Album',
          'duration': 180,
          'isrc': 'USABC1234567',
        },
      ];
      container = setup();
      await container.read(libraryProvider.future);
      await waitFor(() async => (await db.list()).isNotEmpty);
      final original = (await db.list()).single;
      expect(original.fileSize, 5);
      expect(original.track.isrc, 'USABC1234567');
      expect(await db.find(song), isNotNull);
      final moved = '${dir.path}/album/old.flac';
      await Directory('${dir.path}/album').create();
      await file.rename(moved);
      bridge.scan.single['filePath'] = moved;
      container.invalidate(libraryProvider);
      await container.read(libraryProvider.future);
      await waitFor(() async => (await db.list()).single.filePath == moved);
      expect((await db.list()).single.filePath, moved);
      await db.remove(original.id);
      container.invalidate(libraryProvider);
      await container.read(libraryProvider.future);
      expect(await db.list(), isEmpty);
    },
  );
  test(
    'first library scan continues backfill beyond its first bounded page',
    () async {
      for (var i = 0; i < 260; i++) {
        final file = await File(
          '${dir.path}/old-$i.flac',
        ).writeAsString('audio');
        bridge.scan.add({
          'filePath': file.path,
          'trackName': 'Old $i',
          'artistName': 'Artist',
        });
      }
      container = setup();
      await container.read(libraryProvider.future);
      await waitFor(() async => (await db.list(limit: 300)).length == 260);
      container.invalidate(libraryProvider);
      await container.read(libraryProvider.future);
      expect(await db.list(limit: 300), hasLength(260));
    },
  );
  test(
    'downloaded indicators do not collide for equal IDs from different providers',
    () async {
      const qobuz = Track(
        id: '42',
        source: 'qobuz',
        name: 'One',
        artists: 'Artist',
      );
      const tidal = Track(
        id: '42',
        source: 'tidal',
        name: 'Other',
        artists: 'Else',
      );
      final file = await File('${dir.path}/qobuz.flac').writeAsString('audio');
      await db.upsert(
        HistoryEntry(
          id: 'one',
          track: qobuz,
          service: 'qobuz',
          filePath: file.path,
          downloadedAt: DateTime.now(),
        ),
      );
      container = setup();
      final matches = await container.read(
        downloadedTracksProvider(HistoryLookupBatch([qobuz, tidal])).future,
      );
      expect(matches, contains(historyLookupKey(qobuz)));
      expect(matches, isNot(contains(historyLookupKey(tidal))));
    },
  );
  for (final native in [false, true]) {
    for (final seeded in [false, true]) {
      test(
        'same title does not block ${native ? "native" : "Dart"} download (scan=$seeded)',
        () async {
          const explicit = Track(
            id: 'qobuz:1',
            source: 'qobuz',
            name: 'Song',
            artists: 'Artist',
            albumName: 'Album',
            durationMs: 180000,
            isrc: 'EXPLICIT',
            explicit: true,
          );
          final file = await File(
            '${dir.path}/explicit.flac',
          ).writeAsString('audio');
          final row = HistoryEntry(
            id: 'old',
            track: seeded ? song : explicit,
            service: 'qobuz',
            filePath: file.path,
            downloadedAt: DateTime.now(),
          );
          if (seeded) {
            await db.backfill(dir.path, [row]);
          } else {
            await db.upsert(row);
          }
          final worker = Worker(file.path)..withPath = true;
          bridge.result = {'success': true, 'file_path': file.path};
          container = setup(worker: native ? worker : null);
          await container
              .read(downloadQueueProvider.notifier)
              .enqueue(
                const Track(
                  id: 'qobuz:2',
                  source: 'qobuz',
                  name: 'Song',
                  artists: 'Artist',
                  albumName: 'Album',
                  durationMs: 180000,
                  isrc: 'CLEAN',
                  explicit: false,
                ),
              );
          await waitFor(() => (native ? worker.starts : bridge.downloads) == 1);
          expect(native ? worker.starts : bridge.downloads, 1);
          expect(
            container.read(downloadQueueProvider).single.alreadyInLibrary,
            isFalse,
          );
        },
      );
    }
    for (final all in [false, true]) {
      for (final fromHistory in [false, true]) {
        test(
          '${all ? "retryAllFailed" : "retry"} checks ${fromHistory ? "history" : "index"} for ${native ? "native" : "Dart"}',
          () async {
            const track = Track(
              id: 'qobuz:retry',
              name: 'Retry',
              artists: 'Artist',
              isrc: 'RETRY',
            );
            final file = await File(
              '${dir.path}/Artist/retry.flac',
            ).create(recursive: true);
            await file.writeAsString('audio');
            final worker = Worker(file.path)
              ..withPath = true
              ..error = 'network error';
            bridge.result = {'success': false, 'error': 'network error'};
            container = setup(worker: native ? worker : null);
            final queue = container.read(downloadQueueProvider.notifier);
            await queue.enqueue(track);
            await waitFor(
              () =>
                  container.read(downloadQueueProvider).single.status ==
                  'failed',
            );
            if (fromHistory) {
              await db.upsert(
                HistoryEntry(
                  id: 'existing',
                  track: track,
                  service: 'qobuz',
                  filePath: file.path,
                  downloadedAt: DateTime.now(),
                ),
              );
            } else {
              bridge.indexedPath = file.path;
            }
            if (all) {
              queue.retryAllFailed();
            } else {
              queue.retry(container.read(downloadQueueProvider).single.itemId);
            }
            await waitFor(
              () => [
                'done',
                'failed',
              ].contains(container.read(downloadQueueProvider).single.status),
            );
            expect(
              container.read(downloadQueueProvider).single.alreadyInLibrary,
              isTrue,
            );
            expect(native ? worker.starts : bridge.downloads, 1);
          },
        );
      }
    }
    test(
      'downloadAnyway bypasses history and index for ${native ? "native" : "Dart"}',
      () async {
        const track = Track(
          id: 'qobuz:42',
          source: 'qobuz',
          name: 'Song',
          artists: 'Artist',
          isrc: 'SAME',
        );
        final file = await File(
          '${dir.path}/existing.flac',
        ).writeAsString('audio');
        bridge.result = {'success': true, 'file_path': file.path};
        final worker = Worker(file.path)..withPath = true;
        container = setup(worker: native ? worker : null);
        final queue = container.read(downloadQueueProvider.notifier);
        await queue.pause();
        await queue.enqueue(track, service: 'qobuz', quality: 'FLAC', playlistName: 'Mix');
        await db.upsert(HistoryEntry(
          id: 'existing', track: track, service: 'qobuz',
          filePath: file.path, downloadedAt: DateTime.now(),
        ));
        bridge.indexedPath = file.path;
        await queue.resume();
        await waitFor(() => container.read(downloadQueueProvider).single.status == 'done');
        expect(
          container.read(downloadQueueProvider).single.alreadyInLibrary,
          isTrue,
        );
        queue.downloadAnyway(container.read(downloadQueueProvider).single.itemId);
        await waitFor(() => (native ? worker.starts : bridge.downloads) == 1);
        expect(native ? worker.starts : bridge.downloads, 1);
        final request = native ? worker.lastRequest : bridge.lastRequest?.toJson();
        expect(request?['bypass_duplicate_check'], isTrue);
        expect(request?['download_root'], dir.path);
        expect(container.read(downloadQueueProvider).single.service, 'qobuz');
        expect(container.read(downloadQueueProvider).single.quality, 'FLAC');
        expect(container.read(downloadQueueProvider).single.playlistName, 'Mix');
      },
    );
  }
  test('native duplicate batch refreshes the watched library once', () async {
    final file = await File('${dir.path}/indexed.flac').writeAsString('audio');
    container = setup(worker: Worker(file.path)..withPath = true);
    final subscription = container.listen(libraryProvider, (_, _) {});
    addTearDown(subscription.close);
    await container.read(libraryProvider.future);
    bridge.scans = 0;
    final queue = container.read(downloadQueueProvider.notifier);
    await queue.pause();
    for (var i = 0; i < 5; i++) {
      await queue.enqueue(
        Track(
          id: 'qobuz:$i',
          name: 'Song $i',
          artists: 'Artist',
          isrc: 'ISRC$i',
        ),
      );
    }
    bridge.indexedPath = file.path;
    await queue.resume();
    await waitFor(
      () => container
          .read(downloadQueueProvider)
          .every((e) => e.status == 'done'),
    );
    await settle();
    expect(bridge.scans, 1);
  });
  for (final native in [false, true]) {
    test(
      'history precheck prevents ${native ? 'native' : 'Dart'} work, missing file permits download',
      () async {
        final file = await File(
          '${dir.path}/Artist/existing.flac',
        ).create(recursive: true);
        await file.writeAsString('audio');
        await db.upsert(
          HistoryEntry(
            id: 'existing',
            track: song,
            service: 'qobuz',
            filePath: file.path,
            downloadedAt: DateTime.now(),
          ),
        );
        final worker = Worker(file.path)..withPath = true;
        bridge.result = {'success': true, 'file_path': file.path};
        container = setup(worker: native ? worker : null);
        final queue = container.read(downloadQueueProvider.notifier);
        final result = await queue.enqueueBatch([song]);
        expect(result, (added: 0, downloaded: 1, queued: 0));
        expect(bridge.downloads, 0);
        expect(worker.starts, 0);
        expect(container.read(downloadQueueProvider), isEmpty);
        // A newer matching row in a different folder cannot mask the target.
        final other = await File('${dir.path}/elsewhere.flac').writeAsString('audio');
        await db.upsert(HistoryEntry(
          id: 'elsewhere', track: song, service: 'qobuz', filePath: other.path,
          downloadedAt: DateTime.now().add(const Duration(seconds: 1)),
        ));
        expect(await queue.enqueueBatch([song]), (added: 0, downloaded: 1, queued: 0));
        expect(await queue.enqueue(song), isTrue);
        expect(container.read(downloadQueueProvider).single.status, 'queued');
        await waitFor(() => container.read(downloadQueueProvider).single.status == 'done');
        expect(container.read(downloadQueueProvider).single.filePath, file.path);
        await file.delete();
        expect(await queue.enqueueBatch([song]), (added: 1, downloaded: 0, queued: 0));
        await waitFor(() => (native ? worker.starts : bridge.downloads) == 1);
        expect(native ? worker.starts : bridge.downloads, 1);
      },
    );
  }
}
