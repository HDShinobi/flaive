import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lossless_music_download/services/folder_cover_writer.dart';

void main() {
  test(
    'keeps existing covers and catches a cover arriving during the fetch',
    () async {
      final root = Directory('${Directory.systemTemp.path}/codex-scratch');
      await root.create(recursive: true);
      final album = await root.createTemp('folder-cover-test-');
      addTearDown(() => album.delete(recursive: true));
      final song = await File('${album.path}/song.flac').writeAsString('audio');
      Future<void> writeCover() => writeFolderCover(
        outputDir: album.path,
        filePath: song.path,
        coverUrl: 'https://example.com/cover.png',
      );

      var requests = 0;
      MockClient client() => MockClient((_) async {
        requests++;
        await File('${album.path}/cover.jpg').writeAsString('user art');
        return http.Response(
          'new art',
          200,
          headers: {'content-type': 'image/jpeg'},
        );
      });
      for (final name in ['folder.jpg', 'folder.png', 'cover.jpg']) {
        final existing = await File(
          '${album.path}/$name',
        ).writeAsString('user art');
        await http.runWithClient(writeCover, client);
        expect(requests, 0);
        expect(await existing.readAsString(), 'user art');
        await existing.delete();
      }

      await http.runWithClient(writeCover, client);
      expect(requests, 1);
      expect(await File('${album.path}/cover.jpg').readAsString(), 'user art');
      expect(await album.list().length, 2);
    },
  );
}
