import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/screens/album_screen.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/album_track_row.dart';

Future<List<String>> _pump(
  WidgetTester tester, {
  required bool downloaded,
  String artists = 'A',
}) async {
  final calls = <String>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: appTheme(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      home: Scaffold(
        body: AlbumTrackRow(
          number: 3,
          track: Track(
            id: 'deezer:12',
            name: 'Song',
            artists: artists,
            durationMs: 227000,
          ),
          albumArtist: 'A',
          downloaded: downloaded,
          onDownload: () => calls.add('download'),
          onCopyLink: () => calls.add('copy'),
        ),
      ),
    ),
  );
  return calls;
}

void main() {
  testWidgets('a new song downloads with one tap', (tester) async {
    final calls = await _pump(tester, downloaded: false);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('3:47'), findsOneWidget);
    await tester.tap(find.byTooltip('Download'));
    expect(calls, ['download']);
  });

  testWidgets('a downloaded song keeps its menu, with Download again', (
    tester,
  ) async {
    final calls = await _pump(tester, downloaded: true);
    expect(find.byKey(const Key('historyDownloaded')), findsOneWidget);
    expect(find.byTooltip('Download'), findsNothing);

    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Download again'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('link'));
    await tester.pumpAndSettle();
    expect(calls, ['download', 'copy']);
  });

  testWidgets('names the artist only when it differs from the album', (
    tester,
  ) async {
    await _pump(tester, downloaded: false, artists: 'A, Guest');
    expect(find.text('A, Guest · 3:47'), findsOneWidget);
  });

  test('song length', () {
    expect(formatTrackLength(227000), '3:47');
    expect(formatTrackLength(59999), '0:59');
    expect(formatTrackLength(3729000), '1:02:09');
  });

  test('album facts are left out when songs do not carry them', () {
    Track song({int? ms, String? date}) =>
        Track(id: 'x', name: 'x', artists: '', durationMs: ms, releaseDate: date);
    expect(albumMinutes([song(ms: 61000), song(ms: 60000)]), 3);
    expect(albumMinutes([song(ms: 60000), song()]), isNull);
    expect(albumYear([song(), song(date: '2026-05-01')], 'album'), '2026');
    expect(albumYear([song(date: '2026-05-01')], 'playlist'), isNull);
    expect(albumYear([song(date: '05/01')], 'album'), isNull);
  });
}
