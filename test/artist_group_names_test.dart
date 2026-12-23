import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/services/download_paths.dart';

/// The engine (FLAC tags), PrimaryArtist.kt (FFmpeg-tagged formats) and
/// download_paths.dart (folders) must agree on which names stay whole.
/// An upstream sync that extends the engine's list fails here.
void main() {
  List<String> namesIn(String path, RegExp list) {
    final body = list.firstMatch(File(path).readAsStringSync())!.group(1)!;
    return [
      for (final m in RegExp('"([^"]+)"').allMatches(body)) m.group(1)!,
    ];
  }

  test('group names match the engine', () {
    final engine = namesIn(
      'rust_backend/crates/core/src/tags/write/artists.rs',
      RegExp(r'ARTIST_GROUP_NAMES: &\[&str\] = &\[(.*?)\];', dotAll: true),
    );
    final kotlin = namesIn(
      'android/app/src/main/kotlin/xyz/losslessmusic/app/PrimaryArtist.kt',
      RegExp(r'groupNames = listOf\((.*?)\n    \)', dotAll: true),
    );
    expect(engine, isNotEmpty);
    expect(kotlin, engine);
    expect(
      artistGroupNamesWithComma,
      engine.where((name) => name.contains(',')).toList(),
    );
  });
}
