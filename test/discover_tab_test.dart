import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/engine_version.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/models/store_extension.dart';
import 'package:lossless_music_download/providers/discover_provider.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/widgets/discover_tab.dart';

// ---------------------------------------------------------------------------
// Fake DiscoverController — returns a fixed list without network I/O.
// ---------------------------------------------------------------------------
class _FakeDiscoverController extends DiscoverController {
  final List<StoreExtension> _list;
  _FakeDiscoverController(this._list);

  @override
  Future<List<StoreExtension>> build() async => _list;
}

class _RefreshingDiscoverController extends DiscoverController {
  int fetches = 0;
  final List<StoreExtension> initial;
  _RefreshingDiscoverController(this.initial);

  @override
  Future<List<StoreExtension>> build() async {
    fetches++;
    return fetches == 1
        ? initial
        : [_fakeStoreExt(displayName: 'Refreshed Plugin', version: '2.0.0')];
  }
}

// ---------------------------------------------------------------------------
// Fake DiscoverController — always throws (simulates AsyncError).
// ---------------------------------------------------------------------------
class _ErrorDiscoverController extends DiscoverController {
  int fetches = 0;

  @override
  Future<List<StoreExtension>> build() async {
    fetches++;
    throw Exception('network error');
  }
}

// ---------------------------------------------------------------------------
// Fake AggregatorUrlNotifier — returns a fixed URL without SharedPreferences.
// ---------------------------------------------------------------------------
class _FakeAggregatorUrlNotifier extends AggregatorUrlNotifier {
  final String _url;
  _FakeAggregatorUrlNotifier([this._url = 'https://example.com/repos.json']);

  @override
  String build() => _url;

  @override
  Future<void> load() async {}
}

// ---------------------------------------------------------------------------
// Fake BackendBridge — no MethodChannel calls.
// ---------------------------------------------------------------------------
class _FakeBridge extends BackendBridge {
  @override
  Future<void> setExtensionStorageMasterKey(String masterKey) async {}

  @override
  Future<void> initExtensionSystem(String ext, String data) async {}

  @override
  Future<List<InstalledExtension>> getInstalledExtensions() async => [];
}

// ---------------------------------------------------------------------------
// Helper — creates a StoreExtension with sensible defaults.
// ---------------------------------------------------------------------------
StoreExtension _fakeStoreExt({
  String id = 'test-ext',
  String displayName = 'Test Extension',
  String category = 'metadata',
  String version = '1.0.0',
  String? minAppVersion,
}) =>
    StoreExtension(
      id: id,
      displayName: displayName,
      version: version,
      description: 'A fake store extension',
      category: category,
      downloadUrl: 'https://example.com/test-ext.zip',
      sourceName: 'test-registry',
      minAppVersion: minAppVersion,
    );

// ---------------------------------------------------------------------------
// Helper — pumps DiscoverTab inside ProviderScope + MaterialApp (en).
// ---------------------------------------------------------------------------
Future<void> pumpDiscoverTab(
  WidgetTester tester, {
  required List<StoreExtension> catalog,
  List<InstalledExtension> installed = const [],
  DiscoverController Function()? discoverController,
}) async {
  final fakeBridge = _FakeBridge();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        // Discover catalog
        discoverProvider.overrideWith(
          discoverController ?? () => _FakeDiscoverController(catalog),
        ),
        // Aggregator URL
        aggregatorUrlProvider.overrideWith(
          () => _FakeAggregatorUrlNotifier('https://example.com/repos.json'),
        ),
        // Installed extensions — empty list (no MethodChannel calls)
        backendBridgeProvider.overrideWithValue(fakeBridge),
        appDirsProvider.overrideWithValue(
          Future.value(('/fake/ext', '/fake/data')),
        ),
        // Optionally override installed extensions list directly
        extensionsProvider.overrideWith(
          () => _FakeExtensionsController(installed),
        ),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: Scaffold(body: DiscoverTab()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

// ---------------------------------------------------------------------------
// Helper — pumps DiscoverTab with error state from discoverProvider.
// ---------------------------------------------------------------------------
Future<void> pumpDiscoverTabError(WidgetTester tester) async {
  final fakeBridge = _FakeBridge();

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        discoverProvider.overrideWith(() => _ErrorDiscoverController()),
        aggregatorUrlProvider.overrideWith(
          () => _FakeAggregatorUrlNotifier('https://example.com/repos.json'),
        ),
        backendBridgeProvider.overrideWithValue(fakeBridge),
        appDirsProvider.overrideWithValue(
          Future.value(('/fake/ext', '/fake/data')),
        ),
        extensionsProvider.overrideWith(
          () => _FakeExtensionsController(const []),
        ),
      ],
      child: const MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale('en'),
        home: Scaffold(body: DiscoverTab()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

// ---------------------------------------------------------------------------
// Fake ExtensionsController — returns a fixed installed list.
// ---------------------------------------------------------------------------
class _FakeExtensionsController extends ExtensionsController {
  final List<InstalledExtension> _list;
  _FakeExtensionsController(this._list);

  @override
  Future<List<InstalledExtension>> build() async => _list;
}

InstalledExtension _fakeInstalledExt({
  required String id,
  String displayName = 'Installed Ext',
}) =>
    InstalledExtension(
      id: id,
      name: id,
      version: '1.0.0',
      enabled: true,
      types: const [],
      displayName: displayName,
      description: 'An installed extension',
      status: 'active',
      permissions: const [],
      hasMetadataProvider: false,
      hasDownloadProvider: false,
      hasLyricsProvider: false,
    );

// ---------------------------------------------------------------------------
// Tests
// ---------------------------------------------------------------------------
void main() {
  group('DiscoverTab', () {
    testWidgets(
      'shows catalog item displayName and Install button when data is loaded',
      (tester) async {
        await pumpDiscoverTab(
          tester,
          catalog: [_fakeStoreExt(displayName: 'Awesome Plugin')],
        );

        // The extension's display name should be visible.
        expect(find.text('Awesome Plugin'), findsOneWidget);

        // An "Install" button should appear (en locale).
        expect(find.text('Install'), findsOneWidget);
      },
    );

    testWidgets(
      'shows empty-state text when catalog data is empty',
      (tester) async {
        await pumpDiscoverTab(tester, catalog: []);

        // en value of discoverEmpty
        expect(
          find.text('No extensions yet. Check the aggregator source.'),
          findsOneWidget,
        );
      },
    );

    // M5: error state shows discoverError string
    testWidgets(
      'shows discoverError string when discoverProvider is AsyncError',
      (tester) async {
        await pumpDiscoverTabError(tester);

        // en value of discoverError
        expect(
          find.text('Could not load list. Check the source/URL.'),
          findsOneWidget,
        );
      },
    );

    // M5: extension matching installed list shows "Installed" label, no install button
    testWidgets(
      'shows installed label and no tappable install button for installed extension',
      (tester) async {
        const installedId = 'my-ext';

        await pumpDiscoverTab(
          tester,
          catalog: [
            _fakeStoreExt(id: installedId, displayName: 'My Extension'),
          ],
          installed: [_fakeInstalledExt(id: installedId)],
        );

        // "Installed" label (en) should be visible
        expect(find.text('Installed'), findsOneWidget);

        // The install button must NOT be tappable — verify by checking that
        // no enabled TextButton with "Install" text exists.
        final installButtons = tester.widgetList<TextButton>(
          find.widgetWithText(TextButton, 'Install'),
        );
        for (final btn in installButtons) {
          expect(btn.onPressed, isNull,
              reason: 'Install button must be disabled for installed extension');
        }
      },
    );

    testWidgets('disables install for an unsupported engine requirement',
        (tester) async {
      await pumpDiscoverTab(
        tester,
        catalog: [_fakeStoreExt(minAppVersion: '99.0.0')],
      );
      expect(find.textContaining('Requires engine 99.0.0'), findsOneWidget);
      final button = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Install'),
      );
      expect(button.onPressed, isNull);
    });

    for (final minimum in [kEngineVersion, '5.5.0', null]) {
      testWidgets('allows install with minimum engine $minimum', (tester) async {
        await pumpDiscoverTab(
          tester,
          catalog: [_fakeStoreExt(minAppVersion: minimum)],
        );
        final button = tester.widget<TextButton>(
          find.widgetWithText(TextButton, 'Install'),
        );
        expect(button.onPressed, isNotNull);
        expect(find.textContaining('Requires engine'), findsNothing);
      });
    }

    testWidgets('does not offer an incompatible installed update',
        (tester) async {
      await pumpDiscoverTab(
        tester,
        catalog: [_fakeStoreExt(version: '2.0.0', minAppVersion: '99.0.0')],
        installed: [_fakeInstalledExt(id: 'test-ext')],
      );
      expect(find.textContaining('Requires engine 99.0.0'), findsOneWidget);
      expect(find.text('Update to v2.0.0'), findsNothing);
      expect(find.text('Installed'), findsOneWidget);
    });

    for (final empty in [false, true]) {
      testWidgets('pull-to-refresh refetches catalog (empty: $empty)',
          (tester) async {
        final controller = _RefreshingDiscoverController(
          empty ? [] : [_fakeStoreExt(displayName: 'Original Plugin')],
        );
        await pumpDiscoverTab(
          tester,
          catalog: const [],
          discoverController: () => controller,
          installed: [_fakeInstalledExt(id: 'test-ext')],
        );
        await tester.drag(
          find.byType(Scrollable).last,
          const Offset(0, 400),
        );
        await tester.pumpAndSettle();
        expect(find.text('Refreshed Plugin'), findsOneWidget);
        expect(find.text('Update to v2.0.0'), findsOneWidget);
      });
    }

    testWidgets('pull-to-refresh retries from error without throwing',
        (tester) async {
      final controller = _ErrorDiscoverController();
      await pumpDiscoverTab(
        tester,
        catalog: const [],
        discoverController: () => controller,
      );
      final errorText = find.text('Could not load list. Check the source/URL.');
      expect(errorText, findsOneWidget);
      final initialFetches = controller.fetches;

      await tester.drag(errorText, const Offset(0, 400));
      await tester.pumpAndSettle();

      expect(controller.fetches, greaterThan(initialFetches));
      expect(tester.takeException(), isNull);
      expect(errorText, findsOneWidget);
    });

    // Regression: cancelling the change-aggregator dialog must not throw
    // "A TextEditingController was used after being disposed".
    testWidgets(
      'cancelling the change-aggregator dialog does not throw',
      (tester) async {
        await pumpDiscoverTab(tester, catalog: [_fakeStoreExt()]);

        await tester.tap(find.text('Change')); // changeAggregator (en)
        await tester.pumpAndSettle();
        expect(find.byType(TextField), findsOneWidget); // dialog open

        await tester.tap(find.text('Cancel')); // cancel (en)
        await tester.pumpAndSettle(); // drive the dismiss animation

        expect(tester.takeException(), isNull);
        expect(find.byType(TextField), findsNothing); // dialog closed
      },
    );

    testWidgets(
      'shows an Update button (not "Installed") when an installed extension has a newer catalog version',
      (tester) async {
        await pumpDiscoverTab(
          tester,
          catalog: [_fakeStoreExt(id: 'test-ext', version: '2.0.0')],
          installed: [_fakeInstalledExt(id: 'test-ext')], // v1.0.0
        );

        expect(find.text('Update to v2.0.0'), findsOneWidget);
        expect(find.text('Installed'), findsNothing);
      },
    );
  });
}
