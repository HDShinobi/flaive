import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/screens/album_screen.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';

/// Records how the album/playlist resolution called the backend.
class _RecordingBridge extends BackendBridge {
  final List<List<String>> metadataCalls = [];
  final List<String> urlCalls = [];

  @override
  Future<Map<String, dynamic>?> getProviderMetadata(
      String providerId, String resourceType, String resourceId) async {
    metadataCalls.add([providerId, resourceType, resourceId]);
    return {
      'track_list': [
        {'id': 't1', 'name': 'Track', 'artists': 'A'}
      ]
    };
  }

  @override
  Future<Map<String, dynamic>?> handleUrl(String url) async {
    urlCalls.add(url);
    return {
      'type': 'playlist',
      'tracks': [
        {'id': 't1', 'name': 'Track', 'artists': 'A'}
      ]
    };
  }
}

void main() {
  test('bulk download inherits album header cover only for albums', () {
    const track = Track(id: '1', name: 'Song', artists: 'A', isrc: 'ISRC');
    const header = ' //example.com/album.png ';
    final albumTrack = albumDownloadTrack(track, 'album', header);
    expect(albumTrack.coverUrl, 'https://example.com/album.png');
    expect(albumTrack.isrc, track.isrc);
    expect(albumDownloadTrack(track, 'playlist', header), same(track));
    expect(albumDownloadTrack(albumTrack, 'album', 'https://example.com/other.png'),
        same(albumTrack));
  });

  test('playlist tracks do not reuse artwork inherited from the collection', () {
    const cover = 'https://example.com/playlist.jpg';
    final data = albumFromProviderMetadata({
      'playlist_info': {'cover_url': cover},
      'track_list': [
        {'id': '1', 'album_id': 'a', 'provider_id': '', 'images': cover},
        {'id': '2', 'album_id': 'b', 'cover_url': 'https://example.com/own.jpg'},
      ],
    }, const AlbumRouteArgs(
      id: 'provider:p', name: 'Playlist', artist: 'A', resourceType: 'playlist',
    ));
    expect(data.tracks.first.source, 'provider');
    expect(data.tracks.first.albumId, 'a');
    expect(data.tracks.first.coverUrl, isNull);
    expect(data.tracks.last.coverUrl, 'https://example.com/own.jpg');
  });

  group('resolveAlbumData resource type', () {
    test('playlist provider:id resolves via getProviderMetadata "playlist"',
        () async {
      final b = _RecordingBridge();
      await resolveAlbumData(
        b,
        const AlbumRouteArgs(
            id: 'spotify-web:pl1', name: 'P', artist: '', resourceType: 'playlist'),
      );
      expect(b.metadataCalls.single, ['spotify-web', 'playlist', 'pl1']);
    });

    test('playlist bare id resolves via the /playlist/ Spotify URL', () async {
      final b = _RecordingBridge();
      final data = await resolveAlbumData(
        b,
        const AlbumRouteArgs(
            id: 'pl9', name: 'P', artist: '', resourceType: 'playlist'),
      );
      expect(b.urlCalls.single, 'https://open.spotify.com/playlist/pl9');
      expect(data.tracks, hasLength(1));
    });

    test('album is still the default resource type', () async {
      final b = _RecordingBridge();
      await resolveAlbumData(
        b,
        const AlbumRouteArgs(id: 'deezer:1', name: 'A', artist: ''),
      );
      expect(b.metadataCalls.single, ['deezer', 'album', '1']);
    });
  });
}
