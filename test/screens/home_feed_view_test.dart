import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lossless_music_download/models/home_feed.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/screens/album_screen.dart';
import 'package:lossless_music_download/screens/home_feed_view.dart';
import 'package:lossless_music_download/theme/app_theme.dart';

import '../helpers/sample_covers.dart';

HomeFeedItem _item(String name, {String type = 'album', int? cover}) =>
    HomeFeedItem(
      id: name,
      type: type,
      name: name,
      coverUrl: cover == null ? null : sampleCover(cover),
      providerId: 'demo',
    );

void main() {
  test('the first item with a cover and a known kind leads', () {
    final lead = leadFeedItem([
      HomeFeedSection(
        title: 'One',
        items: [_item('no cover'), _item('odd', type: 'genre', cover: 1)],
      ),
      HomeFeedSection(title: 'Two', items: [_item('this', cover: 2)]),
    ]);
    expect(lead?.item.name, 'this');
    expect(lead?.section, 'Two');
    expect(leadFeedItem([]), isNull);
  });

  testWidgets('the same album in two rows opens with its own hero', (
    tester,
  ) async {
    useSampleCovers();
    AlbumRouteArgs? opened;
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(
            body: HomeFeedView(
              sections: [
                HomeFeedSection(title: 'A', items: [_item('Lead', cover: 1)]),
                HomeFeedSection(title: 'B', items: [_item('Same', cover: 2)]),
                HomeFeedSection(title: 'C', items: [_item('Same', cover: 2)]),
              ],
              onDownload: (_, _) {},
            ),
          ),
        ),
        GoRoute(
          path: '/search/album',
          builder: (_, state) {
            opened = state.extra! as AlbumRouteArgs;
            return Scaffold(
              body: Hero(tag: opened!.heroTag!, child: const Text('Album page')),
            );
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp.router(
          theme: appTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    // The lead is not listed a second time under its own section.
    expect(find.text('Lead'), findsOneWidget);
    expect(find.text('Open album'), findsOneWidget);

    await tester.ensureVisible(find.text('Same').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Same').last);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Album page'), findsOneWidget);
    expect(opened!.id, 'demo:Same');
  });
}
