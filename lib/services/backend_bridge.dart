import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../models/track.dart';
import '../models/lyrics_settings.dart';
import '../models/installed_extension.dart';
import '../models/download_request.dart';
import '../models/download_progress.dart';
import '../models/audio_quality.dart';
import '../models/server_status.dart';

/// Fires when a signed-session browser-auth challenge (see
/// [BackendBridge.getExtensionPendingAuth]) completes, successfully or not.
class ExtensionSessionGrantEvent {
  final String extensionId;
  final bool success;

  const ExtensionSessionGrantEvent({
    required this.extensionId,
    required this.success,
  });
}

class BackendBridge {
  BackendBridge([MethodChannel? channel])
      : _c = channel ?? const MethodChannel('xyz.losslessmusic/native');
  final MethodChannel _c;

  StreamController<ExtensionSessionGrantEvent>? _sessionGrantController;

  /// Fires when the native side finishes exchanging a
  /// spotiflac://session-grant deep link for an extension.
  ///
  /// Registers the incoming-call handler lazily (only once something listens)
  /// rather than in the constructor -- setMethodCallHandler requires a live
  /// WidgetsFlutterBinding, which many existing unit tests never initialize.
  Stream<ExtensionSessionGrantEvent> get extensionSessionGrantEvents {
    var controller = _sessionGrantController;
    if (controller == null) {
      controller = StreamController<ExtensionSessionGrantEvent>.broadcast();
      _sessionGrantController = controller;
      _c.setMethodCallHandler(_handleNativeCall);
    }
    return controller.stream;
  }

  Future<void> _handleNativeCall(MethodCall call) async {
    if (call.method != 'extensionSessionGrantCompleted') return;
    final args = Map<String, dynamic>.from(call.arguments as Map);
    // Guaranteed non-null: this handler is only ever registered by the
    // extensionSessionGrantEvents getter, which sets the controller first.
    _sessionGrantController!.add(ExtensionSessionGrantEvent(
      extensionId: (args['extension_id'] ?? '').toString(),
      success: args['success'] == true,
    ));
  }

  /// Returns the pending browser-auth challenge for [extensionId] (if any) —
  /// `{"auth_url": ..., "callback_url": ...}` — or null when there's none.
  Future<Map<String, dynamic>?> getExtensionPendingAuth(
    String extensionId,
  ) async {
    final raw = await _c.invokeMethod<String>(
      'getExtensionPendingAuth',
      {'extensionId': extensionId},
    );
    if (raw == null || raw.isEmpty) return null;
    return Map<String, dynamic>.from(jsonDecode(raw));
  }

  /// Finishes a verification from the return link the user pasted, for when the
  /// browser did not come back by itself. Also fires
  /// [extensionSessionGrantEvents], as the browser's own return does.
  Future<bool> completeSessionGrant({
    required String state,
    required String grant,
  }) async =>
      await _c.invokeMethod<bool>(
          'completeSessionGrant', {'state': state, 'grant': grant}) ??
      false;

  static const _progressChannel = EventChannel('xyz.losslessmusic/progress');

  /// Installs the keystore-backed master key used to encrypt extension storage
  /// at rest (v4.9.5). MUST be called before [initExtensionSystem] — the engine
  /// refuses to configure extension directories until the key is set.
  Future<void> setExtensionStorageMasterKey(String masterKey) =>
      _c.invokeMethod('setExtensionStorageMasterKey', {'masterKey': masterKey});

  Future<void> initExtensionSystem(String extDir, String dataDir) async {
    final lyrics = await LyricsSettings.load();
    await _c.invokeMethod('initExtensionSystem', {
      'extDir': extDir, 'dataDir': dataDir,
      'providers_json': lyrics.providersJson, 'options_json': lyrics.optionsJson,
    });
  }

  Future<void> setLyricsProviders(List<String> providers) =>
      _c.invokeMethod('setLyricsProviders', {'providers_json': jsonEncode(providers)});

  Future<void> setLyricsFetchOptions(Map<String, Object> options) =>
      _c.invokeMethod('setLyricsFetchOptions', {'options_json': jsonEncode(options)});

  Future<String?> installExtension(String path) =>
      _c.invokeMethod<String>('loadExtensionFromPath', {'path': path});

  /// Loads every persisted extension under [dirPath] into the runtime. Must be
  /// called after [initExtensionSystem] on startup, otherwise extensions
  /// installed in a previous session stay on disk but are absent from
  /// [getInstalledExtensions]. Returns the backend JSON summary (ignored here).
  Future<String?> loadExtensionsFromDir(String dirPath) =>
      _c.invokeMethod<String>('loadExtensionsFromDir', {'dirPath': dirPath});

  Future<List<InstalledExtension>> getInstalledExtensions() async {
    final raw = await _c.invokeMethod<String>('getInstalledExtensions');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    final list = decoded is List ? decoded : (decoded['extensions'] as List? ?? []);
    return list.map((e) => InstalledExtension.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<void> setExtensionEnabled(String id, bool enabled) =>
      _c.invokeMethod('setExtensionEnabled', {'id': id, 'enabled': enabled});

  Future<void> removeExtension(String id) => _c.invokeMethod('removeExtension', {'id': id});

  Future<List<Track>> searchTracks(
    String query, {
    int limit = 20,
    bool includeExtensions = true,
  }) async {
    final raw = await _c.invokeMethod<String>(
      'searchTracks',
      {'query': query, 'limit': limit, 'includeExtensions': includeExtensions},
    );
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    final list = decoded is List ? decoded : (decoded['tracks'] as List? ?? []);
    return list.map((e) => Track.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  Future<Map<String, dynamic>> downloadByStrategy(DownloadRequest req) async {
    final raw = await _c.invokeMethod<String>(
      'downloadByStrategy',
      {'requestJson': jsonEncode(req.toJson())},
    );
    return raw == null || raw.isEmpty ? {} : Map<String, dynamic>.from(jsonDecode(raw));
  }

  Future<List<DownloadProgress>> getAllProgress() async {
    final raw = await _c.invokeMethod<String>('getAllProgress');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    final List<dynamic> list = decoded is List
        ? decoded
        : ((decoded['items'] as Map?)?.values.toList() ?? []);
    return list.map((e) => DownloadProgress.fromJson(Map<String, dynamic>.from(e))).toList();
  }

  /// Real-time progress stream — uses EventChannel on Android (pushed by
  /// native at ~300 ms intervals), falls back to 1-second polling elsewhere.
  Stream<List<DownloadProgress>> progressStream() {
    if (Platform.isAndroid) {
      return _progressChannel.receiveBroadcastStream().map((event) {
        final raw = event as String? ?? '';
        if (raw.isEmpty) return const <DownloadProgress>[];
        final decoded = jsonDecode(raw);
        final list = decoded is List
            ? decoded
            : ((decoded['items'] as Map?)?.values.toList() ?? []);
        return list
            .map((e) => DownloadProgress.fromJson(
                Map<String, dynamic>.from(e as Map)))
            .toList();
      }).handleError((Object e, StackTrace st) {
        // Log deserialization errors; do NOT close the stream.
        debugPrint('[progressStream] error: $e');
      });
    }
    // Non-Android fallback: poll getAllProgress every second.
    return Stream.periodic(const Duration(seconds: 1)).asyncMap(
      (_) => getAllProgress().catchError((_) => const <DownloadProgress>[]),
    );
  }

  Future<void> cancelDownload(String itemId) =>
      _c.invokeMethod('cancelDownload', {'itemId': itemId});

  /// Probes a local audio file's measured quality (bit depth, sample rate,
  /// bitrate, codec). Returns null if the path cannot be probed.
  Future<AudioQuality?> getAudioQuality(String path) async {
    final raw = await _c.invokeMethod<String>('getAudioQuality', {'path': path});
    if (raw == null || raw.isEmpty) return null;
    return AudioQuality.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
  }

  /// Resolves a shared/deep-link URL (Spotify, Deezer, ...) via the installed
  /// extensions. Returns the decoded result map ({type, track|tracks, ...}) or
  /// null if nothing handled it.
  Future<Map<String, dynamic>?> handleUrl(String url) async {
    final raw = await _c.invokeMethod<String>('handleUrl', {'url': url});
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  }

  /// Lists the songs behind a file-host link or Downcode code: `title`,
  /// `tracks`, `cover_url`, `skipped`, and `archives` whose songs
  /// [openImportArchive] lists; or `forward_url` for a link an extension
  /// handles; or `error_code` and `error`.
  ///
  /// [password] opens an archive the link itself points to.
  Future<Map<String, dynamic>> resolveImport(
    String input, {
    String? password,
  }) async {
    final raw = await _c.invokeMethod<String>('resolveImport', {
      'input': input,
      'password': password,
    });
    return Map<String, dynamic>.from(jsonDecode(raw!) as Map);
  }

  /// The songs of one of the `archives` that [resolveImport] named, in the
  /// same shape. [file] may also hold a `password`.
  Future<Map<String, dynamic>> openImportArchive(
    String path,
    Map<String, dynamic> file,
  ) async {
    final raw = await _c.invokeMethod<String>('openImportArchive', {
      'path': path,
      'file': jsonEncode(file),
    });
    return Map<String, dynamic>.from(jsonDecode(raw!) as Map);
  }

  /// Fetches metadata for [resourceType] ("artist", "album", "track") with
  /// [resourceId] (provider-native, no prefix) from [providerId] extension.
  /// Returns the decoded map or null on error/empty.
  Future<Map<String, dynamic>?> getProviderMetadata(
    String providerId,
    String resourceType,
    String resourceId,
  ) async {
    final raw = await _c.invokeMethod<String>('getProviderMetadata', {
      'providerId': providerId,
      'resourceType': resourceType,
      'resourceId': resourceId,
    });
    if (raw == null || raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
  }

  /// Fetches lyrics as LRC text. With [filePath] empty, fetches online from the
  /// configured lyrics providers; otherwise reads embedded lyrics from the file.
  /// Returns empty string when no lyrics are found.
  Future<String> getLyricsLRC({
    String spotifyId = '',
    required String trackName,
    required String artistName,
    String filePath = '',
    int durationMs = 0,
  }) async {
    final raw = await _c.invokeMethod<String>('getLyricsLRC', {
      'spotifyId': spotifyId,
      'trackName': trackName,
      'artistName': artistName,
      'filePath': filePath,
      'durationMs': durationMs,
    });
    return raw ?? '';
  }

  /// Writes [metadata] (lowercase tag keys: title, artist, album, album_artist,
  /// date, genre, track_number, lyrics, cover_path, …) into the file at
  /// [filePath]. Returns the backend result map; `method` is "native"/"native_*"
  /// for formats the Go backend tags directly (FLAC/WAV/AIFF/APE), or "ffmpeg"
  /// (with a `fields` map) for lossy formats the caller must finish via FFmpeg.
  Future<Map<String, dynamic>> editFileMetadata(
    String filePath,
    Map<String, String> metadata,
  ) async {
    final raw = await _c.invokeMethod<String>('editFileMetadata', {
      'filePath': filePath,
      'metadataJson': jsonEncode(metadata),
    });
    return raw == null || raw.isEmpty
        ? {}
        : Map<String, dynamic>.from(jsonDecode(raw));
  }

  /// Re-fetches metadata/cover/lyrics for an existing local file from the
  /// configured providers and re-embeds them. [request] matches the backend
  /// reEnrichRequest shape. Returns the enriched result map.
  Future<Map<String, dynamic>> reEnrichFile(Map<String, dynamic> request) async {
    final raw = await _c.invokeMethod<String>(
      'reEnrichFile',
      {'requestJson': jsonEncode(request)},
    );
    return raw == null || raw.isEmpty
        ? {}
        : Map<String, dynamic>.from(jsonDecode(raw));
  }

  /// Runs an extension's custom (entity) search. [options] typically carries
  /// `{'filter': 'artist'|'album', 'limit': n}`. Returns entity maps
  /// ({id, name, artists, images, item_type, provider_id, ...}).
  Future<List<Map<String, dynamic>>> customSearch(
    String extensionId,
    String query, {
    Map<String, dynamic>? options,
  }) async {
    final raw = await _c.invokeMethod<String>('customSearchWithExtension', {
      'extensionId': extensionId,
      'query': query,
      'optionsJson': options == null ? '' : jsonEncode(options),
    });
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    return decoded is List
        ? decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : <Map<String, dynamic>>[];
  }

  /// Lists installed extensions that support custom (entity) search.
  ///
  /// Upstream v4.8.5 retired the dedicated `GetSearchProvidersJSON` export and
  /// folded search capability into the installed-extensions payload's
  /// `search_behavior` field. We derive the same {id,display_name,placeholder,
  /// primary,icon} shape here so callers stay unchanged — mirroring upstream's
  /// own data flow keeps future syncs cheap.
  Future<List<Map<String, dynamic>>> getSearchProviders() async {
    final raw = await _c.invokeMethod<String>('getInstalledExtensions');
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    final list = decoded is List
        ? decoded
        : (decoded['extensions'] as List? ?? const []);
    final providers = <Map<String, dynamic>>[];
    for (final e in list) {
      final m = Map<String, dynamic>.from(e as Map);
      final sb = m['search_behavior'];
      if (sb is! Map || sb['enabled'] != true) continue;
      providers.add({
        'id': (m['id'] ?? '').toString(),
        'display_name': (m['display_name'] ?? m['name'] ?? '').toString(),
        'placeholder': (sb['placeholder'] ?? '').toString(),
        'primary': sb['primary'] == true,
        'icon': (sb['icon'] ?? '').toString(),
      });
    }
    return providers;
  }

  Future<void> setDownloadDirectory(String path) =>
      _c.invokeMethod('setDownloadDirectory', {'path': path});

  Future<void> allowDownloadDir(String path) =>
      _c.invokeMethod('allowDownloadDir', {'path': path});

  Future<Map<String, dynamic>> checkDuplicate(String outputDir, String isrc) async {
    final raw = await _c.invokeMethod<String>(
      'checkDuplicate',
      {'outputDir': outputDir, 'isrc': isrc},
    );
    return raw == null || raw.isEmpty ? {} : Map<String, dynamic>.from(jsonDecode(raw));
  }

  Future<Map<String, dynamic>> getExtensionSettings(String id) async {
    final raw = await _c.invokeMethod<String>('getExtensionSettings', {'id': id});
    if (raw == null || raw.isEmpty) return {};
    return Map<String, dynamic>.from(jsonDecode(raw));
  }

  Future<void> setExtensionSettings(String id, Map<String, dynamic> settings) =>
      _c.invokeMethod('setExtensionSettings', {'id': id, 'settingsJson': jsonEncode(settings)});

  Future<List<String>> getDownloadPriority() async {
    final raw = await _c.invokeMethod<String>('getDownloadPriority');
    return raw == null || raw.isEmpty ? [] : (jsonDecode(raw) as List).map((e) => e.toString()).toList();
  }

  Future<void> setDownloadPriority(List<String> ids) =>
      _c.invokeMethod('setDownloadPriority', {'priorityJson': jsonEncode(ids)});

  Future<List<String>> getMetadataPriority() async {
    final raw = await _c.invokeMethod<String>('getMetadataPriority');
    return raw == null || raw.isEmpty ? [] : (jsonDecode(raw) as List).map((e) => e.toString()).toList();
  }

  Future<void> setMetadataPriority(List<String> ids) =>
      _c.invokeMethod('setMetadataPriority', {'priorityJson': jsonEncode(ids)});

  /// Fetches the home feed for [extensionId]. Returns the decoded envelope
  /// (`{success, sections, ...}`) or null when the native side returns empty.
  Future<Map<String, dynamic>?> getExtensionHomeFeed(String extensionId) async {
    final raw = await _c.invokeMethod<String>(
      'getExtensionHomeFeed',
      {'extensionId': extensionId},
    );
    if (raw == null || raw.isEmpty) return null;
    return Map<String, dynamic>.from(jsonDecode(raw));
  }

  Future<void> setDownloadFallbackProviderIds(List<String> ids) =>
      _c.invokeMethod('setDownloadFallbackProviderIds', {'idsJson': jsonEncode(ids)});

  Future<ServerStatus> startMediaServer(String rootDir, String name) async {
    final raw = await _c.invokeMethod<String>(
      'startMediaServer',
      {'rootDir': rootDir, 'name': name},
    );
    if (raw == null || raw.isEmpty) return ServerStatus.stopped;
    return ServerStatus.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
  }

  Future<void> stopMediaServer() => _c.invokeMethod('stopMediaServer');

  Future<ServerStatus> getMediaServerStatus() async {
    final raw = await _c.invokeMethod<String>('getMediaServerStatus');
    if (raw == null || raw.isEmpty) return ServerStatus.stopped;
    return ServerStatus.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
  }

  /// Sets the directory where the Go library scanner caches extracted cover
  /// art. Must be called once before [scanLibraryFolder].
  Future<void> setLibraryCoverCacheDir(String cacheDir) =>
      _c.invokeMethod('setLibraryCoverCacheDir', {'cacheDir': cacheDir});

  /// Scans [folderPath] for audio files, reads their embedded tags
  /// (ID3/Vorbis/M4A), extracts cover art, and returns a list of metadata
  /// maps matching SpotiFLAC's LibraryScanResult schema.
  Future<List<Map<String, dynamic>>> scanLibraryFolder(String folderPath) async {
    final raw = await _c.invokeMethod<String>(
      'scanLibraryFolder',
      {'folderPath': folderPath},
    );
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    final list = decoded is List ? decoded : <dynamic>[];
    return list
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  /// Returns the engine's complete authenticity verdict without dropping fields.
  Future<Map<String, dynamic>> checkHiResAuthenticity(
    String path, {
    Map<String, dynamic> options = const {},
  }) async {
    final raw = await _c.invokeMethod<String>('checkHiResAuthenticity', {
      'file_path': path,
      'options_json': jsonEncode(options),
    });
    return Map<String, dynamic>.from(jsonDecode(raw!));
  }

  Future<Map<String, dynamic>> invokeExtensionAction(
    String id,
    String action,
  ) async {
    final raw = await _c.invokeMethod<String>('invokeExtensionAction', {
      'id': id,
      'action': action,
    });
    return Map<String, dynamic>.from(jsonDecode(raw!));
  }

  Future<List<({String path, String message})>> getLibraryScanFailures() async {
    final raw = await _c.invokeMethod<String>(
      'getLibraryScanFailures',
      <String, dynamic>{},
    );
    if (raw == null || raw.isEmpty) return [];
    return (jsonDecode(raw) as List)
        .map((e) => (path: e['path'] as String, message: e['message'] as String))
        .toList();
  }
}
