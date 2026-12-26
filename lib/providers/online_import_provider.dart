import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/installed_extension.dart';
import '../models/track.dart';
import '../utils/import_link.dart';
import 'download_queue_provider.dart';
import 'extensions_provider.dart';
import 'search_provider.dart';

/// Songs shown together: those of one archive, or of one folder.
class ImportAlbum {
  const ImportAlbum({
    required this.id,
    required this.title,
    this.tracks,
    this.coverUrl,
    this.skipped = 0,
    this.path = '',
    this.file = const {},
    this.error,
  });

  factory ImportAlbum.fromJson(Map<String, dynamic> json) => ImportAlbum(
    id: json['id'].toString(),
    title: json['title'].toString(),
    path: json['path'].toString(),
    file: Map<String, dynamic>.from(json['file'] as Map),
  );

  final String id;
  final String title;

  /// Null for an archive that was not read yet.
  final List<Track>? tracks;
  final String? coverUrl;
  final int skipped;

  /// The importer's own description of the archive.
  final String path;
  final Map<String, dynamic> file;

  /// Why the archive could not be read.
  final Object? error;

  ImportAlbum _with({OnlineImport? content, Object? error}) => ImportAlbum(
    id: id,
    title: title,
    path: path,
    file: file,
    tracks: content?.tracks ?? tracks,
    coverUrl: content?.coverUrl ?? coverUrl,
    skipped: content?.skipped ?? skipped,
    error: error,
  );
}

/// The songs found behind a pasted link or code.
class OnlineImport {
  const OnlineImport({
    required this.title,
    required this.tracks,
    this.coverUrl,
    this.skipped = 0,
    this.archives = const [],
  });

  final String title;

  /// Songs that are files of their own.
  final List<Track> tracks;

  /// Archives beside them, each an album read on demand.
  final List<ImportAlbum> archives;
  final String? coverUrl;

  /// Files or folders that could not be listed (locked, damaged, too many).
  final int skipped;

  /// Everything as albums: the loose songs by folder, then the archives.
  List<ImportAlbum> get albums {
    final folders = <String, List<Track>>{};
    for (final track in tracks) {
      // Only file hosts give folders; other lists are one album as they are.
      final folder = track.importSource == null ? '' : track.albumName ?? '';
      (folders[folder] ??= []).add(track);
    }
    return [
      for (final MapEntry(:key, :value) in folders.entries)
        ImportAlbum(
          id: 'folder-$key',
          title: key.isEmpty ? title : key,
          tracks: value,
          coverUrl: folders.length == 1 ? coverUrl : null,
        ),
      ...archives,
    ];
  }

  /// Songs known so far.
  List<Track> get allTracks => [
    ...tracks,
    for (final archive in archives) ...?archive.tracks,
  ];
}

/// A failure the import screen can explain; see `importErrorText`.
class OnlineImportFailure implements Exception {
  const OnlineImportFailure(this.code, [this.message]);
  final String code;
  final String? message;
  @override
  String toString() => 'OnlineImportFailure($code): $message';
}

class OnlineImportNotifier extends AsyncNotifier<OnlineImport?> {
  /// Lets a newer link win over a slower, older one.
  int _seq = 0;

  @override
  OnlineImport? build() => null;

  Future<void> resolve(String input) async {
    final text = input.trim();
    if (text.isEmpty) return;
    final seq = ++_seq;
    _wanted.clear();
    _reads.clear();
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() => _resolve(text));
    if (ref.mounted && seq == _seq) state = result;
  }

  /// Archives on screen whose songs are still to be read, in that order.
  final _wanted = <String>{};
  final _reads = <String, Future<ImportAlbum>>{};
  bool _reading = false;

  /// Reads the archive soon, unless [unwant] comes first. One at a time: every
  /// read counts against the host's download limit.
  Future<void> want(String id) async {
    _wanted.add(id);
    if (_reading) return;
    _reading = true;
    try {
      while (ref.mounted && _wanted.isNotEmpty) {
        final next = _wanted.first;
        _wanted.remove(next);
        final album = _archive(next);
        if (album != null && album.tracks == null && album.error == null) {
          await _read(album);
        }
      }
    } finally {
      _reading = false;
    }
  }

  void unwant(String id) => _wanted.remove(id);

  /// Reads an archive again after a failure.
  Future<void> retry(String id) async {
    final album = _archive(id);
    if (album == null) return;
    _replace(album._with());
    await _read(album);
  }

  /// Queues every song of [albums], reading archives as needed. Keeps going
  /// when the screen closes or another link is opened.
  Future<({int added, int downloaded, int queued, int failed})> download(
    List<ImportAlbum> albums,
  ) async {
    final queue = ref.read(downloadQueueProvider.notifier);
    var (added, downloaded, queued, failed) = (0, 0, 0, 0);
    for (final album in albums) {
      final tracks = album.tracks ?? (await _read(album)).tracks;
      if (!ref.mounted) break;
      if (tracks == null) {
        failed++;
        continue;
      }
      final result = await queue.enqueueBatch(
        tracks,
        // The link names exact files; a similar song already here is not one.
        bypassDuplicateCheck: true,
      );
      added += result.added;
      downloaded += result.downloaded;
      queued += result.queued;
    }
    return (added: added, downloaded: downloaded, queued: queued, failed: failed);
  }

  ImportAlbum? _archive(String id) =>
      state.value?.archives.where((e) => e.id == id).firstOrNull;

  /// The archive with its songs or its error; never throws.
  Future<ImportAlbum> _read(ImportAlbum album) {
    final known = _archive(album.id);
    if (known?.tracks != null) return Future.value(known);
    return _reads[album.id] ??= () async {
      final seq = _seq;
      ImportAlbum result;
      try {
        final answer = await ref
            .read(backendBridgeProvider)
            .openImportArchive(album.path, album.file);
        result = album._with(content: _parse(answer));
      } catch (e) {
        result = album._with(error: e);
      }
      if (ref.mounted && seq == _seq) {
        _reads.remove(album.id);
        _replace(result);
      }
      return result;
    }();
  }

  void _replace(ImportAlbum album) {
    final current = state.value;
    if (current == null) return;
    state = AsyncData(
      OnlineImport(
        title: current.title,
        tracks: current.tracks,
        coverUrl: current.coverUrl,
        skipped: current.skipped,
        archives: [
          for (final archive in current.archives)
            archive.id == album.id ? album : archive,
        ],
      ),
    );
  }

  Future<OnlineImport> _resolve(String text) async {
    final answer = await ref
        .read(backendBridgeProvider)
        .resolveImport(firstWebLink(text) ?? text);
    final forward = answer['forward_url']?.toString();
    return forward != null ? _fromExtension(forward) : _parse(answer);
  }

  OnlineImport _parse(Map<String, dynamic> answer) {
    final code = answer['error_code']?.toString();
    if (code != null) {
      throw OnlineImportFailure(code, answer['error']?.toString());
    }
    return OnlineImport(
      title: answer['title']?.toString() ?? '',
      coverUrl: answer['cover_url']?.toString(),
      skipped: (answer['skipped'] as num?)?.toInt() ?? 0,
      tracks: [
        for (final track in (answer['tracks'] as List).whereType<Map>())
          Track.fromJson(Map<String, dynamic>.from(track)),
      ],
      archives: [
        for (final archive
            in (answer['archives'] as List? ?? const []).whereType<Map>())
          ImportAlbum.fromJson(Map<String, dynamic>.from(archive)),
      ],
    );
  }

  Future<OnlineImport> _fromExtension(String url) async {
    final extensions = await ref.read(extensionsProvider.future);
    if (!extensions.any((e) => e.id == kArchiveExtensionId && e.enabled)) {
      throw const OnlineImportFailure('needs_archive');
    }
    final Map<String, dynamic>? result;
    try {
      result = await ref.read(backendBridgeProvider).handleUrl(url);
    } catch (e) {
      throw OnlineImportFailure('network', '$e');
    }
    final tracks = tracksFromUrlResult(result ?? const {});
    if (tracks.isEmpty) throw const OnlineImportFailure('empty');
    return OnlineImport(
      title: result?['name']?.toString() ?? tracks.first.albumName ?? '',
      coverUrl: tracks.first.coverUrl,
      tracks: tracks,
    );
  }
}

final onlineImportProvider =
    AsyncNotifierProvider<OnlineImportNotifier, OnlineImport?>(
      OnlineImportNotifier.new,
    );

/// The code `importErrorText` explains, or null for an unexpected error.
String? onlineImportErrorCode(Object error) =>
    error is OnlineImportFailure ? error.code : null;
