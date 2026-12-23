import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/models/download_request.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/download_dir_provider.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/services/native_download_worker.dart';
import 'package:lossless_music_download/widgets/download_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Bridge extends BackendBridge {
  var engineDownloads = 0;
  @override
  Future<void> setDownloadDirectory(String path) async {}
  @override
  Future<void> allowDownloadDir(String path) async {}
  @override
  Future<Map<String, dynamic>> downloadByStrategy(DownloadRequest request) async {
    engineDownloads++;
    return {'success': true};
  }
}

class _Worker extends NativeDownloadWorker {
  _Worker({this.available = true, this.status = 'done'});
  final bool available;
  final String status;
  final requests = <Map<String, dynamic>>[];
  NativeWorkerSnapshot? _snapshot;

  @override
  bool get isAvailable => available;

  @override
  Future<void> start(List<Map<String, dynamic>> batch,
      {required String runId, Map<String, dynamic> settings = const {}}) async {
    requests.addAll(batch.map((r) =>
        jsonDecode(r['request_json'] as String) as Map<String, dynamic>));
    _snapshot = NativeWorkerSnapshot(runId: runId, isRunning: false, items: [
      for (final r in batch)
        NativeWorkerItemState.fromJson({
          'item_id': r['item_id'],
          'status': status,
          if (status == 'failed') ...{'error': 'limit', 'error_type': 'import_quota'},
        }),
    ]);
  }

  @override
  Future<NativeWorkerSnapshot?> getSnapshot() async => _snapshot;
  @override
  Future<void> stop() async {}
}

class _Extensions extends ExtensionsController {
  _Extensions(this.ids);
  final List<String> ids;
  @override
  Future<List<InstalledExtension>> build() async => [
    for (final id in ids)
      InstalledExtension.fromJson({'id': id, 'enabled': true, 'has_download_provider': true}),
  ];
}

final _song = Track.fromJson({
  'id': 'import-abc', 'name': 'Bài', 'artists': '', 'album_name': 'Album X',
  'import_source': {
    'path': 'Album X/01 Bài.flac',
    'file': {'type': 'drive', 'id': 'f', 'zip': {'offset': 5, 'crc': 4294967295}},
  },
});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  (ProviderContainer, _Bridge) container(_Worker worker, [List<String> providers = const []]) {
    final bridge = _Bridge();
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(bridge),
      downloadDirPathProvider.overrideWithValue(Future.value('/music')),
      nativeDownloadWorkerProvider.overrideWithValue(worker),
      extensionsProvider.overrideWith(() => _Extensions(providers)),
    ]);
    addTearDown(c.dispose);
    return (c, bridge);
  }

  Future<DownloadEntry> settle(ProviderContainer c) async {
    for (var i = 0; i < 100; i++) {
      final entry = c.read(downloadQueueProvider).single;
      if (entry.status == 'done' || entry.status == 'failed') return entry;
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    return c.read(downloadQueueProvider).single;
  }

  test('the source survives JSON and copies', () {
    final copy = Track.fromJson(
        jsonDecode(jsonEncode(_song.withCover('https://x/c.jpg').toJson())) as Map<String, dynamic>);
    expect(copy.importSource, _song.importSource);
    expect(const Track(id: '1', name: 'a', artists: 'b').toJson().containsKey('import_source'), isFalse);
  });

  test('asks the worker for the exact file and leaves its tags alone', () async {
    final worker = _Worker();
    final (c, _) = container(worker);
    await c.read(downloadQueueProvider.notifier).enqueue(_song, bypassDuplicateCheck: true);
    expect((await settle(c)).status, 'done');
    final request = worker.requests.single;
    expect(request['import_source'], _song.importSource);
    expect(request['output_dir'], '/music/Imports');
    expect(request['embed_metadata'], isFalse);
    expect(request['write_lrc_sidecar'], isFalse);
    expect(request['redownload_fake_hires'], isFalse);
    expect(request.containsKey('spotify_id'), isFalse);
  });

  test('a failed import keeps its source for the retry', () async {
    final worker = _Worker(status: 'failed');
    final (c, _) = container(worker);
    await c.read(downloadQueueProvider.notifier).enqueue(_song, bypassDuplicateCheck: true);
    final failed = await settle(c);
    expect(failed.errorType, 'import_quota');
    c.read(downloadQueueProvider.notifier).retryAllFailed();
    for (var i = 0; i < 100 && worker.requests.length < 2; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(worker.requests, hasLength(2));
    expect(worker.requests.last['import_source'], _song.importSource);
  });

  test('without the worker it fails instead of searching by name', () async {
    final (c, bridge) = container(_Worker(available: false));
    await c.read(downloadQueueProvider.notifier).enqueue(_song, bypassDuplicateCheck: true);
    expect((await settle(c)).status, 'failed');
    expect(bridge.engineDownloads, 0);
  });

  test('Archive.org serves its own recordings and nothing else', () async {
    for (final (source, chosen, order, expected) in [
      ('archive-org', 'amazon', ['amazon', 'archive-org'], 'archive-org'),
      ('archive-org', null, ['amazon', 'archive-org'], 'archive-org'),
      ('spotify', null, ['archive-org', 'amazon'], 'amazon'),
      ('spotify', 'amazon', ['archive-org', 'amazon'], 'amazon'),
    ]) {
      final worker = _Worker();
      final (c, _) = container(worker, order);
      await c.read(extensionsProvider.future);
      await c.read(downloadQueueProvider.notifier).enqueue(
          Track(id: 'tape/a.flac', name: 'Live', artists: 'Band', source: source),
          service: chosen, quality: 'HIGH', bypassDuplicateCheck: true);
      await settle(c);
      expect(worker.requests.single['service'], expected, reason: '$source $chosen $order');
      expect(worker.requests.single['spotify_id'], 'tape/a.flac');
      expect(worker.requests.single['quality'], 'HIGH');
    }
    InstalledExtension ext(String id) => InstalledExtension.fromJson({'id': id});
    final all = [ext('amazon'), ext('archive-org')];
    const own = Track(id: 'a', name: 'a', artists: '', source: 'archive-org');
    const other = Track(id: 'b', name: 'b', artists: '');
    expect(downloadSourcesFor([own], all).single.id, 'archive-org');
    expect(downloadSourcesFor([own, other], all).single.id, 'amazon');
  });
}
