import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/services/download_cover_resolver.dart';

Track track({String? source, String? albumId, String? cover, String? isrc}) =>
    Track(
      id: 'tidal:7',
      name: 'Track',
      artists: 'Artist',
      source: source,
      albumId: albumId,
      coverUrl: cover,
      isrc: isrc,
    );

void main() {
  test('existing remote cover bypasses metadata', () async {
    expect(
      await DownloadCoverResolver().resolve(
        track(cover: ' //example.com/existing.jpg '),
        (_, _, _) async => fail('Unnecessary metadata lookup'),
      ),
      'https://example.com/existing.jpg',
    );
  });

  test(
    'album cover lookup is coalesced and keyed by provider and album',
    () async {
      final resolver = DownloadCoverResolver();
      final calls = <(String, String, String)>[];
      final response = Completer<Map<String, dynamic>?>();
      Future<Map<String, dynamic>?> load(
        String provider,
        String type,
        String id,
      ) {
        calls.add((provider, type, id));
        if (provider == 'tidal') return response.future;
        return Future.value({
          'album': {'id': id, 'cover_url': 'https://example.com/other.jpg'},
        });
      }

      final first = resolver.resolve(track(albumId: '1'), load);
      final second = resolver.resolve(track(albumId: '1'), load);
      response.complete({
        'album_info': {
          'id': 1,
          'cover_url': 'null',
          'images': '//example.com/a.jpg',
        },
      });
      expect(await first, 'https://example.com/a.jpg');
      expect(await second, await first);
      expect(
        await resolver.resolve(track(source: 'other', albumId: '1'), load),
        'https://example.com/other.jpg',
      );
      expect(calls, [('tidal', 'album', '1'), ('other', 'album', '1')]);
      resolver.clear();
      await resolver.resolve(track(albumId: '1'), load);
      expect(calls.last, ('tidal', 'album', '1'));
      expect(calls, hasLength(3));
    },
  );

  test('mismatched album and lookup errors leave the cover empty', () async {
    final resolver = DownloadCoverResolver();
    expect(
      await resolver.resolve(
        track(albumId: '1'),
        (_, _, _) async => {
          'album_info': {
            'id': '2',
            'cover_url': 'https://example.com/wrong.jpg',
          },
        },
      ),
      isNull,
    );
    expect(
      await resolver.resolve(track(albumId: '2'), (_, _, _) async {
        throw StateError('metadata offline');
      }),
      isNull,
    );
  });

  test(
    'track lookup uses the native ID and rejects a conflicting ISRC',
    () async {
      final resolver = DownloadCoverResolver();
      Future<Map<String, dynamic>?> load(
        String provider,
        String type,
        String id,
      ) async {
        expect((provider, type, id), ('tidal', 'track', '7'));
        return {
          'track': {
            'isrc': 'us-ab1-23-00001',
            'images': '',
            'cover_url': '//example.com/track.jpg',
          },
        };
      }

      expect(
        await resolver.resolve(track(isrc: 'USAB12300001'), load),
        'https://example.com/track.jpg',
      );
      expect(await resolver.resolve(track(isrc: 'USAB12300002'), load), isNull);
    },
  );

  test('a failed album lookup is retried by the next track', () async {
    final resolver = DownloadCoverResolver();
    var calls = 0;
    Future<Map<String, dynamic>?> load(String p, String t, String id) async {
      calls++;
      if (calls == 1) throw StateError('offline');
      return {
        'album': {'id': id, 'cover_url': 'https://example.com/a.jpg'},
      };
    }

    final t = track(source: 'tidal', albumId: '9');
    expect(await resolver.resolve(t, load), isNull);
    await Future<void>.delayed(Duration.zero);
    expect(await resolver.resolve(t, load), 'https://example.com/a.jpg');
    expect(await resolver.resolve(t, load), 'https://example.com/a.jpg');
    expect(calls, 2);
  });
}
