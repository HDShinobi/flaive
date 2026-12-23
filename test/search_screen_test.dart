import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/models/search_entities.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/providers/search_provider.dart'
    as sp show searchProvider, SearchNotifier;
import 'package:lossless_music_download/screens/search_screen.dart';
import 'package:lossless_music_download/theme/app_theme.dart';

// ---------------------------------------------------------------------------
// Fake SearchNotifier that returns a fixed state without I/O
// ---------------------------------------------------------------------------
class _FakeSearchNotifier extends sp.SearchNotifier {
  final List<Track> _tracks;
  _FakeSearchNotifier(this._tracks);
  final calls = <String>[];

  @override
  SearchResults build() => SearchResults(tracks: _tracks);

  @override
  Future<void> resolveFromUrl(String url) async => calls.add('url $url');

  @override
  Future<void> search(String q) async {
    calls.add('search $q');
    state = AsyncData(
      q.trim().isEmpty ? SearchResults.empty : SearchResults(tracks: _tracks),
    );
  }
}

// ---------------------------------------------------------------------------
// Fake ExtensionsController that returns a fixed list without I/O
// ---------------------------------------------------------------------------
class _FakeExtensionsController extends ExtensionsController {
  final List<InstalledExtension> _list;
  _FakeExtensionsController(this._list);

  @override
  Future<List<InstalledExtension>> build() async => _list;
}

// ---------------------------------------------------------------------------
// Helper: build a minimal InstalledExtension for testing
// ---------------------------------------------------------------------------
InstalledExtension _fakeExt({
  required String id,
  bool enabled = true,
}) =>
    InstalledExtension(
      id: id,
      name: id,
      displayName: id,
      version: '1.0.0',
      description: '',
      status: 'active',
      enabled: enabled,
      types: const ['download'],
      permissions: const [],
      hasMetadataProvider: false,
      hasDownloadProvider: true,
      hasLyricsProvider: false,
    );

// ---------------------------------------------------------------------------
// Helper: pump SearchScreen with given provider overrides
// ---------------------------------------------------------------------------
Future<void> pumpSearchScreen(
  WidgetTester tester, {
  required List<Track> tracks,
  required List<InstalledExtension> extensions,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sp.searchProvider
            .overrideWith(() => _FakeSearchNotifier(tracks)),
        extensionsProvider
            .overrideWith(() => _FakeExtensionsController(extensions)),
      ],
      child: MaterialApp(
        theme: appTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: const SearchScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------
void main() {
  testWidgets('the search box tells links and codes from searches', (tester) async {
    final notifier = _FakeSearchNotifier(const []);
    String? opened;
    final router = GoRouter(
      initialLocation: '/search',
      routes: [
        GoRoute(
          path: '/search',
          builder: (_, _) => const SearchScreen(),
          routes: [
            GoRoute(
              path: 'import',
              builder: (_, s) {
                opened = s.extra as String?;
                return const Scaffold();
              },
            ),
          ],
        ),
      ],
    );
    await tester.pumpWidget(ProviderScope(
      overrides: [
        sp.searchProvider.overrideWith(() => notifier),
        extensionsProvider.overrideWith(() => _FakeExtensionsController(const [])),
      ],
      child: MaterialApp.router(
        theme: appTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        routerConfig: router,
      ),
    ));
    await tester.pumpAndSettle();
    Future<void> submit(String text) async {
      await tester.enterText(find.byType(TextField), text);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    await submit('miles davis');
    await submit('nghe https://archive.org/details/tape');
    expect(notifier.calls, ['search miles davis', 'url https://archive.org/details/tape']);
    await submit(' 1234-5678 ');
    expect(opened, '1234-5678');
    expect(notifier.calls, hasLength(2));
  });

  group('SearchScreen', () {
    testWidgets(
        'shows track name and download icon when results are loaded',
        (tester) async {
      await pumpSearchScreen(
        tester,
        tracks: const [Track(id: '1', name: 'Song', artists: 'A')],
        extensions: [_fakeExt(id: 'source1')],
      );

      // A non-empty query is required to see search results: an empty query
      // now renders the home feed (or its empty state) instead.
      await tester.enterText(find.byType(TextField), 'song');
      await tester.pumpAndSettle();

      expect(find.text('Song'), findsOneWidget);
      expect(find.byIcon(Icons.download_outlined), findsOneWidget);
    });

    testWidgets(
        'shows searchNoSources when results empty and no enabled extensions',
        (tester) async {
      await pumpSearchScreen(
        tester,
        tracks: const [],
        extensions: [],
      );

      // A non-empty query is required to reach the search-results-empty
      // branch: an empty query renders the home feed instead. The fake
      // notifier returns SearchResults(tracks: _tracks) for any non-empty
      // query, and _tracks is empty here, so 'x' still yields empty results.
      await tester.enterText(find.byType(TextField), 'x');
      await tester.pumpAndSettle();

      expect(
        find.text('No sources yet. Install one in Discover.'),
        findsOneWidget,
      );
    });

    testWidgets(
        'shows searchEmpty when results empty and at least one enabled extension',
        (tester) async {
      await pumpSearchScreen(
        tester,
        tracks: const [],
        extensions: [_fakeExt(id: 'source1')],
      );

      // A non-empty query is required to reach the search-results-empty
      // branch: an empty query renders the home feed instead. The fake
      // notifier returns SearchResults(tracks: _tracks) for any non-empty
      // query, and _tracks is empty here, so 'x' still yields empty results.
      await tester.enterText(find.byType(TextField), 'x');
      await tester.pumpAndSettle();

      expect(find.text('No results.'), findsOneWidget);
    });
  });
}
