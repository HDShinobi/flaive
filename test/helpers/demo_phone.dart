import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/home_feed.dart';
import 'package:lossless_music_download/models/download_progress.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/audio_quality_provider.dart';
import 'package:lossless_music_download/providers/download_history_provider.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/providers/home_feed_provider.dart';
import 'package:lossless_music_download/providers/library_provider.dart';
import 'package:lossless_music_download/screens/album_screen.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/floating_nav_bar.dart';

import 'sample_covers.dart';

// Fictional music and a phone frame around a real screen, for previews and
// layout tests.

const demoSongs = [
  ('Bến Cũ', 252),
  ('Chiều Trên Hồ Vắng', 303),
  ('Sương Mỏng', 227),
  ('Mái Chèo', 270),
  ('Gió Đổi Mùa', 241),
  ('Bờ Lau Trắng', 218),
  ('Đêm Không Trăng', 259),
];

Map<String, dynamic> _song(int i) => {
  'id': 'song-$i',
  'name': demoSongs[i].$1,
  'artists': 'Nhã Đình',
  'album_name': 'Chiều Trên Hồ Vắng',
  'cover_url': sampleCover(1),
  'duration_ms': demoSongs[i].$2 * 1000,
  'track_number': i + 1,
  'release_date': '2026-05-01',
  'preview_url': 'https://sample.invalid/$i.mp3',
  'provider_id': 'deezer',
};

class _Bridge extends BackendBridge {
  @override
  Stream<List<DownloadProgress>> progressStream() => const Stream.empty();

  @override
  Future<Map<String, dynamic>?> getProviderMetadata(
    String provider,
    String type,
    String id,
  ) async => type == 'artist'
      ? {
          'artist_info': {
            'name': 'Nhã Đình',
            'images': sampleCover(1),
            'listeners': 48200,
          },
          'top_tracks': [for (var i = 0; i < 6; i++) _song(i)],
          'albums': [
            for (final (i, name) in const [
              'Chiều Trên Hồ Vắng',
              'Lan Đêm',
              'Bậc Nắng',
            ].indexed)
              {
                'id': 'a$i',
                'name': name,
                'album_type': 'album',
                'release_date': '202$i',
                'total_tracks': 10,
                'cover_url': sampleCover(i + 1),
              },
          ],
        }
      : {
          'album_info': {
            'name': 'Chiều Trên Hồ Vắng',
            'artists': 'Nhã Đình',
            'cover_url': sampleCover(1),
          },
          'track_list': [for (var i = 0; i < demoSongs.length; i++) _song(i)],
        };
}

class _Extensions extends ExtensionsController {
  @override
  Future<List<InstalledExtension>> build() async => const [];
}

class _Feed extends HomeFeedController {
  @override
  Future<List<HomeFeedSection>> build() async {
    HomeFeedItem item(int cover, String name, String artist, [String? type]) =>
        HomeFeedItem(
          id: name,
          type: type ?? 'album',
          name: name,
          artists: artist,
          coverUrl: sampleCover(cover),
        );
    return [
      HomeFeedSection(
        title: 'Mới phát hành',
        items: [item(8, 'Đêm Mộc', 'Hạ Miên')],
      ),
      HomeFeedSection(
        title: 'Nghe nhiều tuần này',
        items: [
          item(4, 'Phố Ướt', 'Vũ Hàn'),
          item(3, 'Bậc Nắng', 'Minh Khoát'),
          item(2, 'Lan Đêm', 'Trúc Vy'),
        ],
      ),
      HomeFeedSection(
        title: 'Nghệ sĩ nổi bật',
        items: [
          item(1, 'Nhã Đình', '', 'artist'),
          item(7, 'Vũ Hàn', '', 'artist'),
          item(5, 'Trúc Vy', '', 'artist'),
        ],
      ),
    ];
  }
}

class _Queue extends DownloadQueueController {
  @override
  List<DownloadEntry> build() {
    DownloadEntry entry(
      int cover,
      String name,
      String artist,
      String status, {
      double progress = 0,
      String? error,
      String? source,
    }) => DownloadEntry(
      track: Track(
        id: name,
        name: name,
        artists: artist,
        coverUrl: sampleCover(cover),
      ),
      itemId: name,
      status: status,
      progress: progress,
      bytesReceived: (28400000 * progress).round(),
      totalBytes: progress > 0 ? 28400000 : null,
      speedBytesPerSec: progress > 0 ? 3250000 : null,
      error: error,
      service: source,
      resolvedService: source,
    );
    return [
      entry(7, 'Phím Cũ', 'Vũ Hàn', 'done', source: 'Amazon Music'),
      entry(4, 'Đèn Đường Số 9', 'Vũ Hàn', 'downloading', progress: 0.64),
      entry(1, 'Bến Cũ', 'Nhã Đình', 'downloading', progress: 0.22),
      entry(2, 'Giọt Nước Đọng', 'Trúc Vy', 'queued'),
      entry(5, 'Hồ Dán', 'Minh Khoát', 'failed', error: 'Mất kết nối'),
      entry(3, 'Vệt Nắng Trưa', 'Minh Khoát', 'queued'),
    ];
  }
}

InstalledExtension demoSource(String name, List<(String, String)> qualities) =>
    InstalledExtension(
      id: name,
      name: name,
      displayName: name,
      version: '1',
      description: '',
      status: 'active',
      enabled: true,
      types: const [],
      permissions: const [],
      hasMetadataProvider: false,
      hasDownloadProvider: true,
      hasLyricsProvider: false,
      qualityOptions: [
        for (final (label, description) in qualities)
          ExtensionQualityOption(
            id: label,
            label: label,
            description: description,
          ),
      ],
    );

const demoAlbumArgs = AlbumRouteArgs(
  id: 'demo:1',
  name: 'Chiều Trên Hồ Vắng',
  artist: 'Nhã Đình',
);

final demoLibrary = [
  for (final (i, (album, artist, cover)) in const [
    ('Phố Ướt', 'Vũ Hàn', 4),
    ('Bậc Nắng', 'Minh Khoát', 3),
    ('Lan Đêm', 'Trúc Vy', 2),
    ('Mùa Nước Đổ', 'Hạ Miên', 6),
    ('Cắt Dán', 'Minh Khoát', 5),
  ].indexed)
    LibraryEntry(
      path: '/music/album-$i.flac',
      name: '$album.flac',
      title: album,
      artistName: artist,
      albumName: album,
      format: 'FLAC',
      verified: true,
      sizeBytes: 1800000000,
      coverPath: sampleCover(cover),
    ),
  for (final (i, song) in demoSongs.indexed)
    LibraryEntry(
      path: '/music/$i.flac',
      name: '${song.$1}.flac',
      title: song.$1,
      artistName: 'Nhã Đình',
      albumName: 'Chiều Trên Hồ Vắng',
      trackNumber: i + 1,
      format: 'FLAC',
      sizeBytes: 28400000,
      verified: i.isEven,
      coverPath: sampleCover(1),
    ),
];

/// One phone screen. [size] and [textScale] cover the hard cases.
Widget demoPhone(
  Widget screen, {
  int tab = 0,
  Size size = const Size(390, 844),
  double textScale = 1,
}) => ProviderScope(
  overrides: [
    backendBridgeProvider.overrideWithValue(_Bridge()),
    extensionsProvider.overrideWith(_Extensions.new),
    homeFeedControllerProvider.overrideWith(_Feed.new),
    downloadQueueProvider.overrideWith(_Queue.new),
    downloadedTracksProvider.overrideWith(
      (ref, batch) async => {
        for (final track in batch.tracks.take(2)) historyLookupKey(track),
      },
    ),
    libraryProvider.overrideWith((ref) async => demoLibrary),
    audioQualityProvider.overrideWith((ref, path) async => null),
  ],
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    locale: const Locale('vi'),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    // Above the navigator, so sheets see the phone's size too.
    builder: (context, child) => MediaQuery(
      data: MediaQueryData(
        size: size,
        padding: const EdgeInsets.only(top: 40),
        viewPadding: const EdgeInsets.only(top: 40),
        textScaler: TextScaler.linear(textScale),
      ),
      child: child!,
    ),
    home: Scaffold(
      extendBody: true,
      body: screen,
      bottomNavigationBar: FloatingBars(
        children: [
          FloatingNavBar(
            selectedIndex: tab,
            onSelected: (_) {},
            items: const [
              (icon: Icons.search, label: 'Tìm'),
              (icon: Icons.library_music_outlined, label: 'Thư viện'),
              (icon: Icons.download_outlined, label: 'Hàng đợi'),
              (icon: Icons.wifi_tethering, label: 'Máy chủ'),
              (icon: Icons.settings_outlined, label: 'Cài đặt'),
            ],
          ),
        ],
      ),
    ),
  ),
);

