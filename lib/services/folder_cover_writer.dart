import 'dart:io';

import 'package:http/http.dart' as http;

const _coverNames = ['folder.jpg', 'folder.png', 'cover.jpg'];
const _maxCoverBytes = 10 * 1024 * 1024;

/// Saves artwork only beside a newly finalized local file in its album folder.
Future<void> writeFolderCover({
  required String outputDir,
  required String? filePath,
  required String? coverUrl,
}) async {
  if (filePath == null || coverUrl == null) return;
  Directory? staging;
  bool coverExists(Directory dir) => _coverNames.any(
    (name) =>
        FileSystemEntity.typeSync('${dir.path}/$name', followLinks: false) !=
        FileSystemEntityType.notFound,
  );

  try {
    final url = Uri.parse(coverUrl);
    if (url.scheme != 'http' && url.scheme != 'https') return;
    final dir = Directory(outputDir).absolute;
    final song = File(filePath).absolute;
    if (song.parent.uri.normalizePath() != dir.uri.normalizePath() ||
        !await song.exists() ||
        coverExists(dir)) {
      return;
    }
    final client = http.Client();
    try {
      final response = await client
          .send(http.Request('GET', url))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200 ||
          (response.contentLength ?? 0) > _maxCoverBytes) {
        return;
      }
      final extension = switch (response.headers['content-type']
          ?.split(';')
          .first
          .trim()
          .toLowerCase()) {
        'image/png' => 'png',
        'image/jpeg' => 'jpg',
        _ => null,
      };
      if (extension == null) return;
      staging = await dir.createTemp('.folder-cover-');
      final temp = File('${staging.path}/image');
      final sink = temp.openWrite();
      var size = 0;
      try {
        await sink.addStream(
          response.stream.timeout(const Duration(seconds: 10)).map((chunk) {
            size += chunk.length;
            if (size > _maxCoverBytes) {
              throw const FormatException('Cover too large');
            }
            return chunk;
          }),
        );
      } finally {
        await sink.close();
      }
      if (size > 0 && !coverExists(dir)) {
        temp.renameSync('${dir.path}/folder.$extension');
      }
    } finally {
      client.close();
    }
  } catch (_) {
    // Artwork is optional.
  } finally {
    try {
      await staging?.delete(recursive: true);
    } on FileSystemException {
      // Removing staging files is best effort too.
    }
  }
}
