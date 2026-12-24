import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/screens/album_screen.dart';
import 'package:lossless_music_download/screens/artist_screen.dart';
import 'package:lossless_music_download/screens/library_album_screen.dart';
import 'package:lossless_music_download/screens/library_screen.dart';
import 'package:lossless_music_download/screens/queue_screen.dart';
import 'package:lossless_music_download/screens/search_screen.dart';
import 'package:lossless_music_download/widgets/download_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/demo_phone.dart';
import '../helpers/sample_covers.dart';

/// Opens the download sheet over [behind], as a tap on a song would.
class _WithSheet extends StatefulWidget {
  const _WithSheet({required this.behind, required this.track});

  final Widget behind;
  final Track track;

  @override
  State<_WithSheet> createState() => _WithSheetState();
}

class _WithSheetState extends State<_WithSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // Like showDownloadSheet, but inside this phone: the root navigator here
      // belongs to the golden harness.
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        clipBehavior: Clip.antiAlias,
        builder: (_) => DownloadSheet(
          track: widget.track,
          sources: [
            demoSource('Amazon Music', [
              ('FLAC Best Available', 'Tối đa 24-bit / 192 kHz'),
              ('Opus 320kbps', 'Opus 320 kbps'),
              ('Dolby Atmos (AC-4)', 'AC-4, MP4 passthrough'),
            ]),
            demoSource('YouTube Music', const []),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) => widget.behind;
}

/// Shows the album grid, then waits for every cover.
Future<void> _settle(WidgetTester tester) async {
  // Not pumpAndSettle: a sweeping wave never settles.
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 200));
  }
  final albums = find.descendant(
    of: find.byType(LibraryScreen),
    matching: find.widgetWithText(ChoiceChip, 'Album'),
  );
  for (final chip in tester.widgetList<ChoiceChip>(albums)) {
    chip.onSelected!(true);
  }
  await tester.pump(const Duration(milliseconds: 400));
  await loadCovers(tester);
}

GoldenTestGroup _screens({
  required int columns,
  required Size size,
  double textScale = 1,
}) => GoldenTestGroup(
  columns: columns,
  children: [
    for (final (name, screen, tab) in [
      ('search', const SearchScreen(), 0),
      ('album', const AlbumScreen(args: demoAlbumArgs), 0),
      ('library', const LibraryScreen(), 1),
      (
        'download sheet',
        _WithSheet(
          behind: const AlbumScreen(args: demoAlbumArgs),
          track: Track(
            id: 'song-2',
            name: 'Sương Mỏng',
            artists: 'Nhã Đình',
            coverUrl: sampleCover(1),
          ),
        ),
        0,
      ),
      ('queue', const QueueScreen(), 2),
      ('artist', const ArtistScreen(id: 'demo:2', name: 'Nhã Đình'), 0),
      (
        'library album',
        const LibraryAlbumScreen(
          artistName: 'Nhã Đình',
          albumName: 'Chiều Trên Hồ Vắng',
        ),
        1,
      ),
    ])
      GoldenTestScenario(
        name: name,
        constraints: BoxConstraints.tight(size),
        child: demoPhone(screen, tab: tab, size: size, textScale: textScale),
      ),
  ],
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    useSampleCovers();
  });

  goldenTest(
    'cover-led screens',
    fileName: 'cover_led_screens',
    pumpBeforeTest: _settle,
    builder: () => _screens(columns: 4, size: const Size(390, 844)),
  );

  goldenTest(
    'cover-led screens on a small phone with large text',
    fileName: 'cover_led_screens_small',
    pumpBeforeTest: _settle,
    builder: () =>
        _screens(columns: 4, size: const Size(320, 640), textScale: 1.5),
  );
}
