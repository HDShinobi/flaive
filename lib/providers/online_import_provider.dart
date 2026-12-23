import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/installed_extension.dart';
import '../models/track.dart';
import '../utils/import_link.dart';
import 'extensions_provider.dart';
import 'search_provider.dart';

/// The songs found behind a pasted link or code.
class OnlineImport {
  const OnlineImport({
    required this.title,
    required this.tracks,
    this.coverUrl,
    this.skipped = 0,
  });

  final String title;
  final List<Track> tracks;
  final String? coverUrl;

  /// Files or folders that could not be listed (locked, damaged, too many).
  final int skipped;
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
    state = const AsyncLoading();
    final result = await AsyncValue.guard(() => _resolve(text));
    if (ref.mounted && seq == _seq) state = result;
  }

  Future<OnlineImport> _resolve(String text) async {
    final answer = await ref
        .read(backendBridgeProvider)
        .resolveImport(firstWebLink(text) ?? text);
    final code = answer['error_code']?.toString();
    if (code != null) {
      throw OnlineImportFailure(code, answer['error']?.toString());
    }
    final forward = answer['forward_url']?.toString();
    if (forward != null) return _fromExtension(forward);
    return OnlineImport(
      title: answer['title']?.toString() ?? '',
      coverUrl: answer['cover_url']?.toString(),
      skipped: (answer['skipped'] as num?)?.toInt() ?? 0,
      tracks: [
        for (final track in (answer['tracks'] as List).whereType<Map>())
          Track.fromJson(Map<String, dynamic>.from(track)),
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
