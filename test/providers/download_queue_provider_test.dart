import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lossless_music_download/services/app_log.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/models/download_progress.dart';
import 'package:lossless_music_download/models/download_request.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/download_dir_provider.dart';
import 'package:lossless_music_download/services/native_download_worker.dart';
import 'package:lossless_music_download/providers/download_options_provider.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/services/container_remux_service.dart';
import 'package:lossless_music_download/services/download_paths.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ---------------------------------------------------------------------------
// Controllable fake BackendBridge
// ---------------------------------------------------------------------------

class _FakeBridge extends BackendBridge {
  Map<String, dynamic> downloadResult = {};
  bool throwOnDownload = false;
  Map<String, dynamic>? providerMetadata;
  final metadataCalls = <(String, String, String)>[];
  Future<Map<String, dynamic>> Function(String, Map<String, String>)? editMetadata;

  @override
  Future<Map<String, dynamic>?> getProviderMetadata(
      String providerId, String resourceType, String resourceId) async {
    metadataCalls.add((providerId, resourceType, resourceId));
    return providerMetadata;
  }

  @override
  Future<Map<String, dynamic>> editFileMetadata(
      String path, Map<String, String> fields) async {
    return editMetadata == null ? {} : await editMetadata!(path, fields);
  }

  final List<String> cancelCalls = [];
  Completer<void>? downloadGate;
  final List<DownloadRequest> downloadCalls = [];

  // Returns exists:true when duplicateIsrc is set and matches.
  String? duplicateIsrc;
  final List<String> duplicateDirCalls = [];

  // Records the `filePath` arg of every getLyricsLRC call, and the value to
  // return from it (used to drive the .lrc sidecar writer).
  final List<String> lyricsFilePathCalls = [];
  String lyricsLrcResult = '';

  @override
  Future<String> getLyricsLRC({
    String spotifyId = '',
    required String trackName,
    required String artistName,
    String filePath = '',
    int durationMs = 0,
  }) async {
    lyricsFilePathCalls.add(filePath);
    return lyricsLrcResult;
  }

  @override
  Future<Map<String, dynamic>> checkDuplicate(
      String outputDir, String isrc) async {
    duplicateDirCalls.add(outputDir);
    if (duplicateIsrc != null && duplicateIsrc == isrc) {
      return {'exists': true, 'path': '/fake/existing.flac'};
    }
    return {'exists': false};
  }

  @override
  Future<void> setDownloadDirectory(String path) async {}

  @override
  Future<void> allowDownloadDir(String path) async {}

  @override
  Future<Map<String, dynamic>> downloadByStrategy(DownloadRequest req) async {
    downloadCalls.add(req);
    if (throwOnDownload) throw Exception('download error');
    if (downloadGate case final gate?) await gate.future;
    return downloadResult;
  }

  @override
  Future<List<DownloadProgress>> getAllProgress() async => [];

  @override
  Future<void> cancelDownload(String itemId) async {
    cancelCalls.add(itemId);
  }

  // Needed by _processQueue() priority-seed logic; return empty so the seed
  // branch is exercised without calling the MethodChannel in unit tests.
  @override
  Future<List<String>> getDownloadPriority() async => [];

  @override
  Future<void> setDownloadPriority(List<String> ids) async {}

  @override
  Stream<List<DownloadProgress>> progressStream() => Stream.value(const []);
}

class _FakeExtensions extends ExtensionsController {
  _FakeExtensions(this._list);
  final List<InstalledExtension> _list;
  @override
  Future<List<InstalledExtension>> build() async => _list;
}

// ---------------------------------------------------------------------------
// Helper — build a ProviderContainer with overrides
// ---------------------------------------------------------------------------

ProviderContainer _makeContainer(_FakeBridge bridge) {
  return ProviderContainer(
    overrides: [
      backendBridgeProvider.overrideWithValue(bridge),
      downloadDirPathProvider.overrideWithValue(
        Future.value('/fake/downloads'),
      ),
    ],
  );
}

/// Pump the Dart event loop enough times for _processQueue() to run to
/// completion (a few async hops: downloadDir, getDownloadPriority, bridge).
Future<void> _pump() =>
    Future<void>.delayed(const Duration(milliseconds: 100));

// ---------------------------------------------------------------------------
// Test track fixture
// ---------------------------------------------------------------------------

const _track = Track(
  id: 'test-track-id',
  name: 'Test Song',
  artists: 'Test Artist',
  albumName: 'Test Album',
  isrc: 'USUM71400000',
);

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Dart fallback caches a recovered cover across tracks in a queue run', () async {
    final bridge = _FakeBridge()..providerMetadata = {
      'album_info': {'id': '1', 'images': '//example.com/album.jpg'},
    };
    final c = _makeContainer(bridge);
    addTearDown(c.dispose);
    final queue = c.read(downloadQueueProvider.notifier);
    await queue.pause();
    await queue.enqueue(const Track(id: 'tidal:7', name: 'First', artists: 'A', albumId: '1'));
    await queue.enqueue(const Track(id: 'tidal:8', name: 'Second', artists: 'A', albumId: '1'));
    await queue.resume();
    await _pump();
    expect(bridge.metadataCalls, [('tidal', 'album', '1')]);
    expect(bridge.downloadCalls.map((request) => request.coverUrl),
        List.filled(2, 'https://example.com/album.jpg'));
  });

  for (final embedCover in [true, false]) {
    test('Dart FLAC remux uses result cover when embedding is $embedCover', () async {
      SharedPreferences.setMockInitialValues({
        'embed_cover': embedCover,
        'excluded_download_tags': ['isrc', 'copyright'],
      });
      final root = Directory('${Directory.systemTemp.path}/codex-scratch');
      await root.create(recursive: true);
      final dir = await root.createTemp('download-remux-cover-');
      addTearDown(() => dir.delete(recursive: true));
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => dir.path);
      addTearDown(() => binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, null));
      final source = await File('${dir.path}/song.m4a').writeAsString('mp4');
      final originalRunner = ContainerRemuxService.execRunner;
      addTearDown(() => ContainerRemuxService.execRunner = originalRunner);
      ContainerRemuxService.execRunner = (args) async {
        await File(args.last).writeAsString('flac');
        return true;
      };
      final edited = Completer<Map<String, String>>();
      final bridge = _FakeBridge()..downloadResult = {
        'success': true, 'file_path': source.path, 'decryption_key': 'key',
        'cover_url': 'https://example.com/result.jpg',
      }..editMetadata = (path, fields) async {
        expect(path, '${dir.path}/song.flac');
        if (embedCover) expect(await File(fields['cover_path']!).readAsString(), 'cover');
        edited.complete(fields);
        return {'success': true};
      };
      final c = _makeContainer(bridge);
      addTearDown(c.dispose);
      final requests = <Uri>[];
      await http.runWithClient(() async {
        await c.read(downloadQueueProvider.notifier).enqueue(_track);
        // Real file I/O: poll, since a busy machine exceeds one _pump().
        for (var i = 0; i < 50; i++) {
          await _pump();
          if (c.read(downloadQueueProvider).single.status == 'done') break;
        }
      }, () => MockClient((request) async {
        requests.add(request.url);
        return http.Response('cover', 200);
      }));
      expect(edited.isCompleted, isTrue);
      final fields = await edited.future;
      expect(fields['title'], 'Test Song');
      expect(fields['isrc'], '', reason: 'clears the tag copied by the remux');
      expect(fields['copyright'], '');
      if (embedCover) {
        expect(requests.single.toString(), 'https://example.com/result.jpg');
        expect(File(fields['cover_path']!).existsSync(), isFalse);
      } else {
        expect(requests, isEmpty);
        expect(fields, isNot(contains('cover_path')));
      }
      expect(c.read(downloadQueueProvider).single.status, 'done');
    });
  }

  for (final retryAll in [false, true]) {
    test('playlistName survives ${retryAll ? "retry all failed" : "retry"} in entry and request', () async {
      SharedPreferences.setMockInitialValues({'create_playlist_folder': true});
      final bridge = _FakeBridge()..throwOnDownload = true;
      final c = _makeContainer(bridge);
      addTearDown(c.dispose);
      final queue = c.read(downloadQueueProvider.notifier);
      await queue.enqueue(_track, service: 'qobuz', quality: 'FLAC', playlistName: 'Mix');
      await _pump();
      final failed = c.read(downloadQueueProvider).single;
      expect(failed.status, 'failed');
      await queue.pause();
      if (retryAll) {
        queue.retryAllFailed();
      } else {
        queue.retry(failed.itemId);
      }
      await _pump();
      final retried = c.read(downloadQueueProvider).single;
      expect(retried.itemId, isNot(failed.itemId));
      expect(retried.status, 'queued');
      expect(retried.playlistName, 'Mix');
      expect(retried.service, 'qobuz');
      expect(retried.quality, 'FLAC');
      bridge.throwOnDownload = false;
      await queue.resume();
      await _pump();
      expect(c.read(downloadQueueProvider).single.playlistName, 'Mix');
      expect(bridge.downloadCalls, hasLength(2));
      expect(bridge.downloadCalls.last.outputDir, '/fake/downloads/Mix/Test Artist/Test Album');
    });
  }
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
    final bridge = _FakeBridge()..downloadResult = {'success': true};
    final c = _makeContainer(bridge);
    addTearDown(c.dispose);
    await c.read(downloadQueueProvider.notifier).enqueue(const Track(
      id: 'cold', name: 'Song', artists: 'Artist', albumName: 'Album',
      releaseDate: '2026-11-07'));
    await _pump();
    final json = bridge.downloadCalls.single.toJson();
    expect(json['output_dir'], '/fake/downloads/Album (2026)');
    expect(json['filename_format'], '{title} - {artist}');
    expect(json['artist_tag_mode'], 'primary');
    expect(json['metadata_separators']['genre'], ' / ');
    expect(json['excluded_download_tags'], ['genre', 'isrc']);
    expect(json['embed_metadata'], false);
    expect(json['embed_max_quality_cover'], false);
    expect(json['embed_lyrics'], false);
    expect(json['use_fallback'], false);
  });

  test('pause blocks new work; resume continues; clear only removes done', () async {
    final bridge = _FakeBridge()..downloadResult = {'success': true};
    final c = _makeContainer(bridge);
    addTearDown(c.dispose);
    final q = c.read(downloadQueueProvider.notifier);
    await q.pause();
    await q.enqueue(_track);
    await _pump();
    expect(bridge.downloadCalls, isEmpty);
    expect(c.read(queuePauseReasonProvider), 'paused');
    await q.resume();
    await _pump();
    expect(bridge.downloadCalls, hasLength(1));
    q.clearCompleted();
    expect(c.read(downloadQueueProvider), isEmpty);
    expect(bridge.cancelCalls, isEmpty);
  });

  test('retry all failed preserves intent and leaves queued entries', () async {
    final bridge = _FakeBridge()..downloadResult = {'success': false, 'error': 'bad'};
    final c = _makeContainer(bridge);
    addTearDown(c.dispose);
    final q = c.read(downloadQueueProvider.notifier);
    await q.enqueue(_track, service: 'qobuz', quality: 'FLAC');
    await _pump();
    await q.pause();
    await q.enqueue(const Track(id: 'waiting', name: 'Waiting', artists: 'A'));
    q.retryAllFailed();
    await _pump();
    expect(c.read(downloadQueueProvider), hasLength(2));
    expect(c.read(downloadQueueProvider).every((e) => e.status == 'queued'), true);
    final retried = c.read(downloadQueueProvider).firstWhere((e) => e.track.id == _track.id);
    expect(retried.service, 'qobuz');
    expect(retried.quality, 'FLAC');
  });

  test('Wi-Fi only fallback auto-resumes when an unmetered Wi-Fi returns', () async {
    final bridge = _FakeBridge()..downloadResult = {'success': true};
    var allowed = false;
    final c = ProviderContainer(overrides: [
      backendBridgeProvider.overrideWithValue(bridge),
      downloadDirPathProvider.overrideWithValue(Future.value('/fake/downloads')),
      downloadNetworkAllowedProvider.overrideWith((ref) async => allowed),
    ]);
    addTearDown(c.dispose);
    await c.read(wifiOnlyProvider.notifier).set(true);
    final q = c.read(downloadQueueProvider.notifier);
    await q.enqueue(_track);
    await _pump();
    expect(bridge.downloadCalls, isEmpty);
    expect(c.read(queuePauseReasonProvider), 'waiting_wifi');
    allowed = true;
    await Future<void>.delayed(const Duration(milliseconds: 600));
    expect(bridge.downloadCalls, hasLength(1));
  });

  group('DownloadQueueController', () {
    test('failed download logs the stored error, service and item id', () async {
      final log = AppLog();
      final previousPrint = debugPrint;
      debugPrint = (message, {wrapWidth}) {
        if (message != null) log.capturePrint(message);
      };
      addTearDown(() => debugPrint = previousPrint);
      final bridge = _FakeBridge()
        ..downloadResult = {
          'success': false,
          'error': 'verification_required: complete browser challenge',
          'service': 'qobuz-web',
        };
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);
      final finished = Completer<void>();
      container.listen(downloadQueueProvider, (_, entries) {
        if (entries.any((e) => e.status == 'failed') && !finished.isCompleted) {
          finished.complete();
        }
      });

      await container.read(downloadQueueProvider.notifier).enqueue(
        _track, service: 'amazon', quality: 'flac',
      );
      await finished.future.timeout(const Duration(seconds: 5));

      final entry = container.read(downloadQueueProvider).single;
      final failure = log.entries.singleWhere((e) => e.level == LogLevel.error);
      expect(failure.tag, 'Queue');
      expect(failure.message, contains(entry.error!));
      expect(failure.message, contains(entry.itemId));
      expect(failure.message, contains('qobuz-web'));
      expect(log.entries.where((e) => e.level == LogLevel.warning).single.message,
          contains('qobuz-web'));
    });

    // (a) enqueue adds after duplicate admission; sequential processor sets done
    test(
        'enqueue adds an admitted entry, '
        'then done after processing', () async {
      final bridge = _FakeBridge()..downloadResult = {};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      final notifier = container.read(downloadQueueProvider.notifier);

      await notifier.pause();
      await notifier.enqueue(_track);

      final queuedState = container.read(downloadQueueProvider);
      expect(queuedState, hasLength(1));
      expect(queuedState.first.track, equals(_track));
      expect(queuedState.first.status, equals('queued'));
      expect(bridge.downloadCalls, isEmpty);

      await notifier.resume();
      await _pump();

      final finalState = container.read(downloadQueueProvider);
      expect(finalState, hasLength(1));
      expect(finalState.first.status, equals('done'));
      expect(finalState.first.progress, equals(1.0));
    });

    // (b) success: false → 'failed'
    test('enqueue → failed when downloadByStrategy returns success=false',
        () async {
      final bridge = _FakeBridge()..downloadResult = {'success': false};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      await container.read(downloadQueueProvider.notifier).enqueue(_track);
      await _pump();

      final state = container.read(downloadQueueProvider);
      expect(state.first.status, equals('failed'));
    });

    // (b) error field set → 'failed'
    test('enqueue → failed when downloadByStrategy returns error field',
        () async {
      final bridge = _FakeBridge()
        ..downloadResult = {'error': 'something went wrong'};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      await container.read(downloadQueueProvider.notifier).enqueue(_track);
      await _pump();

      final state = container.read(downloadQueueProvider);
      expect(state.first.status, equals('failed'));
    });

    // (c) throwing → 'failed'
    test('enqueue → failed when downloadByStrategy throws', () async {
      final bridge = _FakeBridge()..throwOnDownload = true;
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      await container.read(downloadQueueProvider.notifier).enqueue(_track);
      await _pump();

      final state = container.read(downloadQueueProvider);
      expect(state.first.status, equals('failed'));
    });

    // (d) remove → entry gone + cancelDownload called
    test('remove removes the entry and calls cancelDownload', () async {
      final bridge = _FakeBridge()..downloadResult = {};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      final notifier = container.read(downloadQueueProvider.notifier);

      await notifier.enqueue(_track);
      final itemId = container.read(downloadQueueProvider).first.itemId;

      await _pump();

      notifier.remove(itemId);

      expect(container.read(downloadQueueProvider), isEmpty);
      expect(bridge.cancelCalls, contains(itemId));
    });

    test('cancel keeps the row as cancelled when the engine then gives up', () async {
      final gate = Completer<void>();
      final bridge = _FakeBridge()
        ..downloadGate = gate
        ..downloadResult = {
          'success': false,
          'error': 'download cancelled',
          'error_type': 'cancelled',
        };
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);
      final notifier = container.read(downloadQueueProvider.notifier);
      await notifier.enqueue(_track);
      await _pump();
      final itemId = container.read(downloadQueueProvider).single.itemId;
      expect(bridge.downloadCalls, hasLength(1));

      notifier.cancel(itemId);
      expect(container.read(downloadQueueProvider).single.status, 'cancelled');
      expect(bridge.cancelCalls, [itemId]);
      gate.complete();
      await _pump();
      expect(container.read(downloadQueueProvider).single.status, 'cancelled');
    });

    for (final sample in [
      (disc: 1, total: 1, template: '{track}. {title}'),
      (disc: 1, total: 2, template: '{disc}-{track}. {title}'),
      (disc: 2, total: 2, template: '{disc}-{track}. {title}'),
      (disc: 2, total: null, template: '{disc}-{track}. {title}'),
      (disc: 2, total: 0, template: '{disc}-{track}. {title}'),
      (disc: null, total: null, template: '{track}. {title}'),
      (disc: null, total: 2, template: '{track}. {title}'),
    ]) {
      test('enqueue disc ${sample.disc}/${sample.total} keeps engine path contract',
          () async {
        final bridge = _FakeBridge();
        final container = _makeContainer(bridge);
        addTearDown(container.dispose);
        await container.read(downloadQueueProvider.notifier).enqueue(Track(
          id: 'disc-track', name: 'Song', artists: 'Artist', albumName: 'Album',
          isrc: 'ISRC', trackNumber: 1,
          discNumber: sample.disc, totalDiscs: sample.total,
        ));
        await _pump();
        final json = bridge.downloadCalls.single.toJson();
        expect(json['filename_format'], sample.template);
        expect(json['disc_number'], sample.disc);
        expect(json['output_dir'], '/fake/downloads/Artist/Album');
        expect(bridge.duplicateDirCalls, ['/fake/downloads/Artist/Album']);
      });
    }

    test('folder template uses the requested quality', () async {
      final bridge = _FakeBridge();
      final c = _makeContainer(bridge);
      addTearDown(c.dispose);
      await c.read(albumFolderTemplateProvider.notifier).set('{album}/{quality}');
      await c.read(downloadQueueProvider.notifier).enqueue(_track, quality: 'LOSSLESS');
      await _pump();
      expect(bridge.downloadCalls.single.outputDir,
        '/fake/downloads/Test Album/LOSSLESS');
      expect(bridge.duplicateDirCalls, [bridge.downloadCalls.single.outputDir]);
    });

    test('persisted folder rules reach queue requests and duplicate lookup', () async {
      SharedPreferences.setMockInitialValues({
        'separate_singles': true, 'album_folder_structure': 'artist_album_singles',
        'single_filename_template': '{title}', 'use_album_artist_for_folders': false,
        'use_primary_artist_only': true,
        'filter_contributing_artists_in_album_artist': true,
      });
      final bridge = _FakeBridge();
      final c = _makeContainer(bridge);
      addTearDown(c.dispose);
      await c.read(downloadQueueProvider.notifier).enqueue(const Track(
        id: 'rules', name: 'Song', artists: 'Track, Guest',
        albumArtist: 'Album; Guest', albumName: 'Record', albumType: 'single',
        isrc: 'ISRC'));
      await _pump();
      final json = bridge.downloadCalls.single.toJson();
      expect(json['output_dir'], '/fake/downloads/Track/Singles');
      expect(json['filename_format'], '{title}');
      expect(json['album_artist'], 'Album');
      expect(json['artist_name'], 'Track, Guest');
      expect(bridge.duplicateDirCalls, [json['output_dir']]);
    });
    test('custom templates and tags share the duplicate pre-check directory', () async {
      final bridge = _FakeBridge();
      final c = _makeContainer(bridge);
      addTearDown(c.dispose);
      await c.read(filenameTemplateProvider.notifier).set('{track}. {title} - {artist}');
      await c.read(albumFolderTemplateProvider.notifier).set('{artist}/{album} ({year})');
      await c.read(artistTagModeProvider.notifier).set('split_vorbis');
      await c.read(metadataSeparatorsProvider.notifier).setField('artist', '; ');
      await c.read(downloadQueueProvider.notifier).enqueue(const Track(
        id: 'custom', name: 'Song', artists: 'Artist', albumName: 'Album',
        releaseDate: '2026-11-07', isrc: 'ISRC', trackNumber: 1,
        discNumber: 2, totalDiscs: 2));
      await _pump();
      final json = bridge.downloadCalls.single.toJson();
      expect(json['output_dir'], '/fake/downloads/Artist/Album (2026)');
      expect(bridge.duplicateDirCalls, [json['output_dir']]);
      expect(json['filename_format'], '{disc}-{track}. {title} - {artist}');
      expect(json['artist_tag_mode'], 'split_vorbis');
      expect(json['metadata_separators']['artist'], '; ');
      // Folder is already resolved, so the engine must not re-parent it.
      expect(json.containsKey('album_folder_template'), isFalse);
    });

    test('enqueue forwards available search tagging metadata', () async {
      final bridge = _FakeBridge();
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);
      await container.read(downloadQueueProvider.notifier).enqueue(Track.fromJson({
        'id': 'track', 'name': 'Song', 'artists': 'Artist',
        'explicit': false, 'barcode': '01234', 'albumType': 'compilation',
        'deezerId': 123, 'playlist_position': 7,
      }));
      await _pump();
      final json = bridge.downloadCalls.single.toJson();
      expect(json['explicit'], false);
      expect(json['upc'], '01234');
      expect(json['album_type'], 'compilation');
      expect(json['deezer_id'], '123');
      expect(json['playlist_position'], 7);
      expect(json['cover_max_dimension'], 0);
    });

    // enqueue builds a DownloadRequest with the correct fields
    test('enqueue passes correct DownloadRequest to bridge', () async {
      final bridge = _FakeBridge()..downloadResult = {};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      await container
          .read(downloadQueueProvider.notifier)
          .enqueue(_track, service: 'mysource', quality: 'lossless');
      await _pump();

      expect(bridge.downloadCalls, hasLength(1));
      final req = bridge.downloadCalls.first;
      final json = req.toJson();
      expect(json['track_name'], 'Test Song');
      expect(json['artist_name'], 'Test Artist');
      expect(json['use_extensions'], isTrue);
      expect(json['use_fallback'], isTrue);
      expect(json['service'], 'mysource');
      expect(json['quality'], 'lossless');
    });

    // Folder layout is resolved by the app, not the engine: the engine flattens
    // any '/' in the filename template, so the artist/album levels have to
    // arrive as part of output_dir with a flat basename template alongside.
    test('enqueue groups the download into artist/album folders', () async {
      final bridge = _FakeBridge()..downloadResult = {};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      await container.read(downloadQueueProvider.notifier).enqueue(_track);
      await _pump();

      final json = bridge.downloadCalls.first.toJson();
      expect(json['output_dir'], '/fake/downloads/Test Artist/Test Album');
      expect(json['filename_format'], isNot(contains('/')));
    });

    // Only sources that wrap lossless audio in MP4 need the flag, and only when
    // the user actually asked for a lossless tier.
    group('requires_container_conversion', () {
      ProviderContainer containerWith(_FakeBridge bridge, {required bool cap}) =>
          ProviderContainer(
            overrides: [
              backendBridgeProvider.overrideWithValue(bridge),
              downloadDirPathProvider
                  .overrideWithValue(Future.value('/fake/downloads')),
              extensionsProvider.overrideWith(
                () => _FakeExtensions([
                  InstalledExtension(
                    id: 'amazon',
                    name: 'amazon',
                    displayName: 'Amazon Music',
                    version: '1.0.0',
                    description: '',
                    status: 'active',
                    enabled: true,
                    types: const ['download'],
                    permissions: const [],
                    hasMetadataProvider: false,
                    hasDownloadProvider: true,
                    hasLyricsProvider: false,
                    capabilities:
                        cap ? const {'requiresContainerConversion': true} : const {},
                  ),
                ]),
              ),
            ],
          );

      Future<bool> flagFor({
        required bool cap,
        required String quality,
      }) async {
        final bridge = _FakeBridge()..downloadResult = {};
        final container = containerWith(bridge, cap: cap);
        addTearDown(container.dispose);
        await container.read(extensionsProvider.future);
        await container
            .read(downloadQueueProvider.notifier)
            .enqueue(_track, service: 'amazon', quality: quality);
        await _pump();
        return bridge.downloadCalls.first.toJson()['requires_container_conversion']
            as bool;
      }

      test('set for a FLAC tier on a source that wraps it in MP4', () async {
        expect(await flagFor(cap: true, quality: 'FLAC_BEST'), isTrue);
        expect(await flagFor(cap: true, quality: 'lossless'), isTrue);
      });

      test('not set for a lossy tier, even on such a source', () async {
        expect(await flagFor(cap: true, quality: 'OPUS_320'), isFalse);
      });

      test('not set for a source that delivers FLAC directly', () async {
        expect(await flagFor(cap: false, quality: 'FLAC_BEST'), isFalse);
      });
    });

    test('enqueue keeps the download flat when folders are turned off',
        () async {
      final bridge = _FakeBridge()..downloadResult = {};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      await container
          .read(folderOrganizationProvider.notifier)
          .set(FolderOrganization.none);
      await container.read(downloadQueueProvider.notifier).enqueue(const Track(
        id: 'multi', name: 'Song', artists: 'Artist',
        trackNumber: 1, discNumber: 2, totalDiscs: 2,
      ));
      await _pump();

      final json = bridge.downloadCalls.first.toJson();
      expect(json['filename_format'], '{artist} - {title}');
      expect(json['output_dir'], '/fake/downloads');
      expect(json['filename_format'], isNot(contains('/')));
    });

    // Task 2: autoFallbackProvider must drive DownloadRequest.useFallback.
    test('enqueue reads autoFallback setting into useFallback', () async {
      final bridge = _FakeBridge()..downloadResult = {};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      // set() writes state synchronously (before its SharedPreferences
      // await) and marks the value as explicit, so the reload microtask in
      // build() won't clobber it — see download_options_provider_test.dart.
      await container.read(autoFallbackProvider.notifier).set(false);

      await container.read(downloadQueueProvider.notifier).enqueue(_track);
      await _pump();

      expect(bridge.downloadCalls, hasLength(1));
      final capturedRequest = bridge.downloadCalls.first;
      expect(capturedRequest.useFallback, isFalse);
    });

    test('enqueue maps the track id to the right backend identifier', () async {
      // qobuz-prefixed id -> qobuz_id, no spotify_id
      final b1 = _FakeBridge()..downloadResult = {};
      final c1 = _makeContainer(b1);
      addTearDown(c1.dispose);
      await c1
          .read(downloadQueueProvider.notifier)
          .enqueue(const Track(id: 'qobuz:12345', name: 'S', artists: 'A'));
      await _pump();
      final j1 = b1.downloadCalls.first.toJson();
      expect(j1['qobuz_id'], '12345');
      expect(j1.containsKey('spotify_id'), isFalse);

      // tidal-prefixed id -> tidal_id, no spotify_id
      final b2 = _FakeBridge()..downloadResult = {};
      final c2 = _makeContainer(b2);
      addTearDown(c2.dispose);
      await c2
          .read(downloadQueueProvider.notifier)
          .enqueue(const Track(id: 'tidal:999', name: 'S', artists: 'A'));
      await _pump();
      final j2 = b2.downloadCalls.first.toJson();
      expect(j2['tidal_id'], '999');
      expect(j2.containsKey('spotify_id'), isFalse);

      // plain id -> spotify_id
      final b3 = _FakeBridge()..downloadResult = {};
      final c3 = _makeContainer(b3);
      addTearDown(c3.dispose);
      await c3
          .read(downloadQueueProvider.notifier)
          .enqueue(const Track(id: 'abc123', name: 'S', artists: 'A'));
      await _pump();
      final j3 = b3.downloadCalls.first.toJson();
      expect(j3['spotify_id'], 'abc123');
      expect(j3.containsKey('qobuz_id'), isFalse);
    });

    // Sequential: second enqueue waits until first download completes
    test('second enqueue is processed after first completes', () async {
      final bridge = _FakeBridge()..downloadResult = {};
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      final notifier = container.read(downloadQueueProvider.notifier);

      const track2 = Track(id: 'track-2', name: 'Song 2', artists: 'Artist B');
      unawaited(notifier.enqueue(_track));
      unawaited(notifier.enqueue(track2));

      // Allow both to complete sequentially.
      await _pump();
      await _pump();

      final state = container.read(downloadQueueProvider);
      expect(state, hasLength(2));
      expect(state.every((e) => e.status == 'done'), isTrue);
      // Both requests should have been sent to the bridge sequentially.
      expect(bridge.downloadCalls, hasLength(2));
    });

    // retry removes old entry and re-enqueues with original service/quality
    test('retry removes old entry and re-enqueues the track', () async {
      final bridge = _FakeBridge()
        ..downloadResult = {'success': false}; // first call fails
      final container = _makeContainer(bridge);
      addTearDown(container.dispose);

      final notifier = container.read(downloadQueueProvider.notifier);

      await notifier.enqueue(_track);
      await _pump();

      final failedId = container.read(downloadQueueProvider).first.itemId;
      expect(container.read(downloadQueueProvider).first.status, 'failed');

      // Now make the bridge succeed for the retry.
      bridge.downloadResult = {};
      bridge.throwOnDownload = false;

      notifier.retry(failedId);
      await _pump();

      final state = container.read(downloadQueueProvider);
      expect(state.where((e) => e.itemId == failedId), isEmpty);
      expect(state, hasLength(1));
      expect(state.first.status, equals('done'));
    });

    group('duplicate detection', () {
      test('retry all preserves a failed row if its recording is already active', () async {
        final bridge = _FakeBridge()..downloadResult = {'success': false, 'error': 'Offline'};
        final c = _makeContainer(bridge);
        addTearDown(c.dispose);
        final queue = c.read(downloadQueueProvider.notifier);
        await queue.enqueue(_track);
        await _pump();
        await queue.enqueue(_track);
        await _pump();
        final failed = c.read(downloadQueueProvider);
        expect(failed.map((e) => e.status), everyElement('failed'));
        expect(failed, hasLength(2));

        await queue.pause();
        queue.retryAllFailed();
        final entries = c.read(downloadQueueProvider);
        expect(entries, hasLength(2));
        expect(entries.where((e) => e.status == 'queued'), hasLength(1));
        expect(entries.where((e) => e.status == 'failed').single.itemId, failed.last.itemId);
      });

      test('bulk admits rows without waiting for any index probe', () async {
        final bridge = _FakeBridge();
        final c = _makeContainer(bridge);
        addTearDown(c.dispose);
        final queue = c.read(downloadQueueProvider.notifier);
        await queue.pause();
        final tracks = List.generate(300, (i) =>
            Track(id: 'track-$i', name: 'Song $i', artists: 'Artist', isrc: 'ISRC$i'));
        expect(await queue.enqueueBatch(tracks), (added: 300, downloaded: 0, queued: 0));
        expect(c.read(downloadQueueProvider), hasLength(300));
        expect(bridge.duplicateDirCalls, isEmpty);
      });

      test('concurrent enqueue skips active ID and normalized ISRC', () async {
        final bridge = _FakeBridge();
        final c = _makeContainer(bridge);
        addTearDown(c.dispose);
        final queue = c.read(downloadQueueProvider.notifier);
        await queue.pause();
        await Future.wait([queue.enqueue(_track), queue.enqueue(_track)]);
        final result = await queue.enqueueBatch([
          const Track(id: 'alternate-id', name: 'Same song', artists: 'A', isrc: ' us-um7-14-00000 '),
          const Track(id: 'new-track', name: 'New', artists: 'A'),
          const Track(id: 'new-track', name: 'New', artists: 'A'),
        ], playlistName: 'Mix');
        expect(result, (added: 1, downloaded: 0, queued: 2));
        expect(c.read(downloadQueueProvider), hasLength(2));
        expect(c.read(downloadQueueProvider).first.playlistName, 'Mix');
      });

      test('single enqueue shows a row before the worker marks it indexed',
          () async {
        final bridge = _FakeBridge();
        bridge.duplicateIsrc = 'USUM71400101'; // matches trackWithIsrc.isrc
        final c = _makeContainer(bridge);
        addTearDown(c.dispose);

        const trackWithIsrc = Track(
          id: 'dup-track',
          name: 'Already Downloaded',
          artists: 'Artist',
          isrc: 'USUM71400101',
        );

        final queue = c.read(downloadQueueProvider.notifier);
        await queue.pause();
        expect(await queue.enqueue(trackWithIsrc), isTrue);
        expect(await queue.enqueue(trackWithIsrc), isFalse);
        expect(c.read(downloadQueueProvider).single.status, 'queued');
        expect(bridge.duplicateDirCalls, isEmpty);
        await queue.resume();
        await _pump();
        final entry = c.read(downloadQueueProvider).single;
        expect(entry.status, 'done');
        expect(entry.alreadyInLibrary, isTrue);
        expect(bridge.downloadCalls, isEmpty);
      });

      // Same scope as the native worker: the resolved album folder, not the
      // download root, so a single elsewhere never blocks an album track.
      test('checks the resolved output folder, not the download root',
          () async {
        final bridge = _FakeBridge()..downloadResult = {};
        final c = _makeContainer(bridge);
        addTearDown(c.dispose);

        const trackWithIsrc = Track(
          id: 'scoped-track',
          name: 'Song',
          artists: 'Test Artist',
          albumName: 'Test Album',
          isrc: 'USUM71400102',
        );

        c.read(downloadQueueProvider.notifier).enqueue(trackWithIsrc);
        await _pump();
        await _pump();

        expect(bridge.duplicateDirCalls,
            ['/fake/downloads/Test Artist/Test Album']);
        expect(bridge.downloadCalls.single.toJson()['download_root'], '/fake/downloads');
        expect(bridge.downloadCalls.single.toJson()['output_dir'],
            '/fake/downloads/Test Artist/Test Album');
      });

      test('proceeds with download when no ISRC', () async {
        final bridge = _FakeBridge();
        bridge.duplicateIsrc = 'USUM71400101';
        bridge.downloadResult = {'success': true};
        final c = _makeContainer(bridge);
        addTearDown(c.dispose);

        // Track without ISRC — cannot check duplicate, so download runs.
        const trackNoIsrc = Track(
          id: 'no-isrc-track',
          name: 'No ISRC Song',
          artists: 'Artist',
        );

        c.read(downloadQueueProvider.notifier).enqueue(trackNoIsrc);
        await _pump();
        await _pump();

        expect(bridge.downloadCalls, hasLength(1));
      });
    });

    test('Dart failure carries the number of attempted sources', () async {
      final bridge = _FakeBridge()..downloadResult = {
        'success': false,
        'error': 'No match',
        'error_type': 'not_found',
        'providers_tried': 3,
        'service': 'qobuz',
      };
      final c = _makeContainer(bridge);
      addTearDown(c.dispose);
      await c.read(downloadQueueProvider.notifier).enqueue(_track);
      await _pump();
      final entry = c.read(downloadQueueProvider).single;
      expect(entry.status, 'failed');
      expect(entry.errorType, 'not_found');
      expect(entry.providersTried, 3);
      expect(entry.error, 'No match');
      expect(entry.verificationService, 'qobuz');
    });

    // The Go backend reports WHICH extension raised a verification error in
    // the result's `service` field (it may differ from the user-chosen source
    // when the error came from a fallback provider, e.g. qobuz-web). The
    // failed entry must carry it so the UI opens the right challenge.
    group('verification service from backend result', () {
      test('failed entry stores backend-reported verification service',
          () async {
        final bridge = _FakeBridge()
          ..downloadResult = {
            'success': false,
            'error': 'Download failed: checkAvailability failed: '
                'Error: VERIFY_REQUIRED at signedJSON',
            'error_type': 'verification_required',
            'service': 'qobuz-web',
          };
        final container = _makeContainer(bridge);
        addTearDown(container.dispose);

        await container
            .read(downloadQueueProvider.notifier)
            .enqueue(_track, service: 'amazon');
        await _pump();

        final entry = container.read(downloadQueueProvider).first;
        expect(entry.status, 'failed');
        // User intent preserved so retry re-enqueues with the same source.
        expect(entry.service, 'amazon');
        expect(entry.verificationService, 'qobuz-web');
      });

      test('failed entry has null verification service when backend omits it',
          () async {
        final bridge = _FakeBridge()
          ..downloadResult = {'success': false, 'error': 'network error'};
        final container = _makeContainer(bridge);
        addTearDown(container.dispose);

        await container
            .read(downloadQueueProvider.notifier)
            .enqueue(_track, service: 'amazon');
        await _pump();

        final entry = container.read(downloadQueueProvider).first;
        expect(entry.status, 'failed');
        expect(entry.verificationService, isNull);
      });
    });

    // On a successful download, the Go backend reports which provider it
    // actually pulled the track from in the result's `service` field (may
    // differ from the user-chosen source after a fallback). The finished
    // entry must carry it so the UI can show the winning provider.
    group('resolved service from backend result', () {
      test('done entry stores backend-reported winning provider', () async {
        final bridge = _FakeBridge()
          ..downloadResult = {'success': true, 'service': 'qobuz'};
        final container = _makeContainer(bridge);
        addTearDown(container.dispose);

        await container
            .read(downloadQueueProvider.notifier)
            .enqueue(_track, service: 'amazon');
        await _pump();

        final entry = container.read(downloadQueueProvider).first;
        expect(entry.status, 'done');
        expect(entry.resolvedService, 'qobuz');
      });
    });

    // Task 4: Dart-path `.lrc` sidecar writer.
    group('.lrc sidecar (Dart path)', () {
      test(
          'writes an online-fetched .lrc sidecar next to the downloaded '
          'file when enabled', () async {
        final tmpDir = Directory.systemTemp.createTempSync('lrc_sidecar_');
        addTearDown(() {
          if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
        });
        final tmpFile = '${tmpDir.path}/song.flac';
        File(tmpFile).writeAsStringSync('fake audio bytes');

        final bridge = _FakeBridge()
          ..downloadResult = {'success': true, 'file_path': tmpFile}
          ..lyricsLrcResult = '[00:01.00]hi';
        final container = _makeContainer(bridge);
        addTearDown(container.dispose);

        await container.read(writeLrcSidecarProvider.notifier).set(true);

        await container.read(downloadQueueProvider.notifier).enqueue(_track);
        await _pump();

        final lrcFile = File('${tmpDir.path}/song.lrc');
        expect(lrcFile.existsSync(), isTrue);
        expect(await lrcFile.readAsString(encoding: utf8), contains('hi'));

        // Pinned: the sidecar fetch must be ONLINE (empty filePath). The Go
        // backend's getLyricsLRC only reads already-embedded lyrics when
        // filePath is set and returns "" on miss -- nothing is embedded yet
        // at this point in the Dart-fallback path -- so a regression back to
        // filePath-mode would silently stop the sidecar from ever writing.
        expect(bridge.lyricsFilePathCalls, isNotEmpty);
        expect(bridge.lyricsFilePathCalls.last, '');
      });

      test('does not write a sidecar for instrumental tracks', () async {
        final tmpDir = Directory.systemTemp.createTempSync('lrc_sidecar_');
        addTearDown(() {
          if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
        });
        final tmpFile = '${tmpDir.path}/song.flac';

        final bridge = _FakeBridge()
          ..downloadResult = {'success': true, 'file_path': tmpFile}
          ..lyricsLrcResult = '[instrumental:true]';
        final container = _makeContainer(bridge);
        addTearDown(container.dispose);

        await container.read(writeLrcSidecarProvider.notifier).set(true);

        await container.read(downloadQueueProvider.notifier).enqueue(_track);
        await _pump();

        expect(File('${tmpDir.path}/song.lrc').existsSync(), isFalse);
      });

      test(
          'does not write an orphan .lrc sidecar when the reported audio '
          'file does not exist on disk', () async {
        final tmpDir = Directory.systemTemp.createTempSync('lrc_sidecar_');
        addTearDown(() {
          if (tmpDir.existsSync()) tmpDir.deleteSync(recursive: true);
        });
        // Deliberately never created on disk -- simulates downloadByStrategy
        // reporting success with a file_path that isn't actually there.
        final tmpFile = '${tmpDir.path}/missing.flac';

        final bridge = _FakeBridge()
          ..downloadResult = {'success': true, 'file_path': tmpFile}
          ..lyricsLrcResult = '[00:01.00]hi';
        final container = _makeContainer(bridge);
        addTearDown(container.dispose);

        await container.read(writeLrcSidecarProvider.notifier).set(true);

        await container.read(downloadQueueProvider.notifier).enqueue(_track);
        await _pump();

        expect(File('${tmpDir.path}/missing.lrc').existsSync(), isFalse);
      });
    });

    test('copyWith carries resolvedService', () {
      const e = DownloadEntry(
        track: _track,
        itemId: 'i1',
        status: 'queued',
        progress: 0,
        bytesReceived: 0,
      );
      final e2 = e.copyWith(status: 'done', resolvedService: 'qobuz');
      expect(e2.resolvedService, 'qobuz');
    });
  });
}
