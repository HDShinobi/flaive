import 'package:flutter/foundation.dart';

import '../models/track.dart';
import '../utils/cover_reference.dart';

class DownloadCoverResolver {
  final _covers = <(String, String, String), Future<String?>>{};

  void clear() => _covers.clear();

  /// Shares one lookup per album/track for the queue run; a failed (null)
  /// lookup is dropped so a later track retries it.
  Future<String?> _cached(
    (String, String, String) key,
    Future<String?> Function() fetch,
  ) {
    final hit = _covers[key];
    if (hit != null) return hit;
    final future = fetch();
    _covers[key] = future;
    future.then((cover) {
      if (cover == null && identical(_covers[key], future)) _covers.remove(key);
    });
    return future;
  }

  Future<String?> resolve(
    Track track,
    Future<Map<String, dynamic>?> Function(String, String, String) load,
  ) async {
    final existing = normalizeRemoteCover(track.coverUrl);
    if (existing != null) return existing;

    final separator = track.id.indexOf(':');
    final prefix = separator > 0 ? track.id.substring(0, separator) : '';
    final source = _identifier(track.source) ?? prefix;
    if (source.isEmpty) return null;
    final albumId = _identifier(track.albumId);
    if (albumId != null) {
      return _cached(('album', source, albumId), () async {
        final result = await _lookup(load, source, 'album', albumId);
        final album = result?['album_info'] ?? result?['album'] ?? result;
        if (album is! Map) return null;
        final returnedId =
            _identifier(album['id']) ?? _identifier(album['album_id']);
        if (returnedId != null && returnedId != albumId) {
          debugPrint('[DownloadQueue] Ignoring cover for a different album');
          return null;
        }
        return normalizeRemoteCover(album['cover_url']) ??
            normalizeRemoteCover(album['images']);
      });
    }

    if (prefix.isNotEmpty && prefix.toLowerCase() != source.toLowerCase()) {
      return null;
    }
    final trackId = _identifier(track.id.substring(separator + 1));
    if (trackId == null) return null;
    return _cached(('track', source, '$trackId|${_isrc(track.isrc) ?? ''}'), () async {
      final result = await _lookup(load, source, 'track', trackId);
      final data = result?['track'];
      if (data is! Map) return null;
      final selectedIsrc = _isrc(track.isrc);
      final returnedIsrc = _isrc(data['isrc']);
      if (selectedIsrc != null &&
          returnedIsrc != null &&
          selectedIsrc != returnedIsrc) {
        debugPrint('[DownloadQueue] Ignoring cover for a different recording');
        return null;
      }
      return normalizeRemoteCover(data['images']) ??
          normalizeRemoteCover(data['cover_url']);
    });
  }

  Future<Map<String, dynamic>?> _lookup(
    Future<Map<String, dynamic>?> Function(String, String, String) load,
    String provider,
    String type,
    String id,
  ) async {
    try {
      final result = await load(
        provider,
        type,
        id,
      ).timeout(const Duration(seconds: 8));
      if (result?['error'] != null) {
        debugPrint(
          '[DownloadQueue] $type cover lookup failed for $provider: ${result?['error']}',
        );
        return null;
      }
      return result;
    } catch (e) {
      debugPrint('[DownloadQueue] $type cover lookup failed for $provider: $e');
      return null;
    }
  }

  static String? _identifier(Object? value) {
    final id = value?.toString().trim();
    return id == null || id.isEmpty || id.toLowerCase() == 'null' ? null : id;
  }

  static String? _isrc(Object? value) => _identifier(
    _identifier(value)?.toUpperCase().replaceAll(RegExp(r'[-\s]'), ''),
  );
}
