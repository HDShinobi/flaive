import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/main.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/providers/onboarding_provider.dart';
import 'package:lossless_music_download/providers/whats_new_provider.dart';
import 'package:lossless_music_download/screens/online_import_screen.dart';
import 'package:lossless_music_download/screens/search_screen.dart';
import 'package:lossless_music_download/screens/settings_screen.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/vendor/spotiflac/share_intent_service.dart';
import 'package:lossless_music_download/widgets/whats_new_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeExtensionsController extends ExtensionsController {
  @override
  Future<List<InstalledExtension>> build() async => const [];
}

class _SeenOnboarding extends OnboardingSeenNotifier {
  @override
  bool build() => true;
}

class _GrantBridge extends BackendBridge {
  _GrantBridge(this.extensionSessionGrantEvents);

  @override
  final Stream<ExtensionSessionGrantEvent> extensionSessionGrantEvents;
}

Future<void> _pumpApp(
  WidgetTester tester, {
  BackendBridge? bridge,
  bool onboarded = true,
  Future<String> Function()? version,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        extensionsProvider.overrideWith(_FakeExtensionsController.new),
        if (onboarded) onboardingSeenProvider.overrideWith(_SeenOnboarding.new),
        readAppVersionProvider.overrideWithValue(
          version ?? () async => '0.16.0',
        ),
        if (bridge != null) backendBridgeProvider.overrideWithValue(bridge),
      ],
      child: const MyApp(),
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  const url = 'https://transfer.it/t/abc';
  const grant = ExtensionSessionGrantEvent(extensionId: 'test', success: true);
  const key = 'whats_new_last_seen';
  final title = find.text('Có gì mới');
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() {
    ShareIntentService().consumePendingUrl();
  });

  testWidgets('finishing onboarding enters search with the release seen', (
    tester,
  ) async {
    await _pumpApp(tester, onboarded: false);
    for (var i = 0; i < 4; i++) {
      await tester.tap(find.text('Tiếp'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Bắt đầu'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(find.byType(WhatsNewSheet), findsNothing);
    expect((await SharedPreferences.getInstance()).getString(key), '0.16.0');
  });

  testWidgets('incoming import closes the sheet opened from About', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({key: '0.16.0'});
    await _pumpApp(tester);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(key); // Prove dismissal writes the version again.
    await tester.tap(find.byTooltip('Cài đặt'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      title,
      300,
      scrollable: find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(find.byType(WhatsNewSheet), findsOneWidget);
    ShareIntentService().injectUrl(url);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(WhatsNewSheet), findsNothing);
    expect(find.byType(OnlineImportScreen), findsOneWidget);
    expect(prefs.getString(key), '0.16.0');
  });

  testWidgets('shows unseen release on launch', (tester) async {
    await _pumpApp(tester);
    expect(title, findsOneWidget);
  });

  testWidgets('skips a release already seen', (tester) async {
    SharedPreferences.setMockInitialValues({key: '0.16.0'});
    await _pumpApp(tester);
    expect(title, findsNothing);
  });

  testWidgets('pending import defers the release without marking it seen', (
    tester,
  ) async {
    ShareIntentService().injectUrl(url);
    await _pumpApp(tester);
    expect(title, findsNothing);
    expect(find.byType(OnlineImportScreen), findsOneWidget);
    expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
  });

  testWidgets('early grant defers the release without marking it seen', (
    tester,
  ) async {
    await _pumpApp(tester, bridge: _GrantBridge(Stream.value(grant)));
    expect(title, findsNothing);
    expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
  });

  testWidgets('incoming import closes the open release sheet', (tester) async {
    await _pumpApp(tester);
    expect(title, findsOneWidget);
    ShareIntentService().injectUrl(url);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(title, findsNothing);
    expect(find.byType(OnlineImportScreen), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString(key), '0.16.0');
  });

  testWidgets('incoming import removes only the sheet below a root dialog', (
    tester,
  ) async {
    await _pumpApp(tester);
    showDialog<void>(
      context: tester.element(title),
      useRootNavigator: true,
      builder: (_) => const AlertDialog(title: Text('Verification help')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Verification help'), findsOneWidget);
    expect(title, findsOneWidget);

    ShareIntentService().injectUrl(url);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(title, findsNothing);
    expect(find.text('Verification help'), findsOneWidget);
    expect(find.byType(OnlineImportScreen), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getString(key), '0.16.0');
  });

  testWidgets('import during version read defers the release without saving', (
    tester,
  ) async {
    final version = Completer<String>();
    await _pumpApp(tester, version: () => version.future);
    ShareIntentService().injectUrl(url);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(OnlineImportScreen), findsOneWidget);
    version.complete('0.16.0');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(title, findsNothing);
    expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
  });

  testWidgets('grant during version read defers the release without saving', (
    tester,
  ) async {
    final grants = StreamController<ExtensionSessionGrantEvent>();
    addTearDown(grants.close);
    final version = Completer<String>();
    await _pumpApp(
      tester,
      bridge: _GrantBridge(grants.stream),
      version: () => version.future,
    );
    grants.add(grant);
    await tester.pump();
    version.complete('0.16.0');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(title, findsNothing);
    expect((await SharedPreferences.getInstance()).containsKey(key), isFalse);
  });

  testWidgets('version failure leaves search usable', (tester) async {
    var attempted = false;
    await _pumpApp(
      tester,
      version: () async {
        attempted = true;
        throw StateError('version unavailable');
      },
    );
    expect(attempted, isTrue);
    expect(find.byType(SearchScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
