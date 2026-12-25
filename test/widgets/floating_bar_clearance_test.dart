import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/screens/album_screen.dart';
import 'package:lossless_music_download/screens/artist_screen.dart';
import 'package:lossless_music_download/screens/library_album_screen.dart';
import 'package:lossless_music_download/screens/library_screen.dart';
import 'package:lossless_music_download/screens/log_screen.dart';
import 'package:lossless_music_download/screens/queue_screen.dart';
import 'package:lossless_music_download/screens/search_screen.dart';
import 'package:lossless_music_download/screens/settings_screen.dart';
import 'package:lossless_music_download/services/app_log.dart';
import 'package:lossless_music_download/widgets/floating_nav_bar.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/demo_phone.dart';
import '../helpers/sample_covers.dart';

/// Pages run behind the floating tab bar, so each must let its last row scroll
/// clear of it.
void main() {
  const size = Size(360, 640);

  for (final (name, screen) in [
    ('search', const SearchScreen()),
    ('album', const AlbumScreen(args: demoAlbumArgs)),
    ('artist', const ArtistScreen(id: 'demo:2', name: 'Nhã Đình')),
    ('library', const LibraryScreen()),
    (
      'library album',
      const LibraryAlbumScreen(
        artistName: 'Nhã Đình',
        albumName: 'Chiều Trên Hồ Vắng',
      ),
    ),
    ('queue', const QueueScreen()),
    ('settings', const SettingsScreen()),
    ('log', const LogScreen()),
  ]) {
    testWidgets('$name scrolls its last row clear of the tab bar', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      useSampleCovers();
      for (var i = 0; i < 40; i++) {
        AppLog.instance.add(LogLevel.info, 'Test', 'line $i');
      }
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(demoPhone(screen, size: size));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }

      final vertical = find.descendant(
        of: find.byWidget(screen),
        matching: find.byWidgetPredicate(
          (w) => w is Scrollable && w.axis == Axis.vertical,
        ),
      );
      // Lazy lists learn their length as they go, so go to the end twice.
      for (var i = 0; i < 3; i++) {
        final position = tester
            .stateList<ScrollableState>(vertical)
            .map((state) => state.position)
            .reduce((a, b) => a.maxScrollExtent >= b.maxScrollExtent ? a : b);
        // The log is a reversed list: its bottom row is at the start.
        position.jumpTo(
          position.axisDirection == AxisDirection.up
              ? position.minScrollExtent
              : position.maxScrollExtent,
        );
        await tester.pump(const Duration(milliseconds: 200));
      }

      final barTop = tester.getTopLeft(find.byType(FloatingNavBar)).dy;
      final lowest = tester
          .widgetList<Text>(
            find.descendant(
              of: find.byWidget(screen),
              matching: find.byType(Text),
            ),
          )
          .map((text) => tester.getBottomLeft(find.byWidget(text).first).dy)
          .reduce((a, b) => a > b ? a : b);
      expect(lowest, lessThanOrEqualTo(barTop));
    });
  }
}
