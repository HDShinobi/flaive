import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/screens/log_screen.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lossless_music_download/main.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/providers/onboarding_provider.dart';
import 'package:lossless_music_download/screens/fallback_sources_screen.dart';
import 'package:lossless_music_download/screens/library_screen.dart';
import 'package:lossless_music_download/screens/settings_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Empty-query search (the default tab) now renders homeFeedControllerProvider,
// which awaits extensionsProvider.future. Override it so that future resolves
// instantly instead of hitting the real (unmocked) native extension bridge.
class _FakeExtensionsController extends ExtensionsController {
  @override
  Future<List<InstalledExtension>> build() async => const [];
}

// A fresh install would route to onboarding; these navigation tests target the
// main shell, so start already past it.
class _SeenOnboarding extends OnboardingSeenNotifier {
  @override
  bool build() => true;
}

void main() {
  // The Library screen awaits downloadDirProvider, which reads SharedPreferences
  // to resolve the (possibly user-chosen) download folder. Seed the in-memory
  // store so getInstance() completes instead of hanging pumpAndSettle.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('tapping Library tab shows Library screen', (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        extensionsProvider.overrideWith(() => _FakeExtensionsController()),
        onboardingSeenProvider.overrideWith(() => _SeenOnboarding()),
      ],
      child: const MyApp(),
    ));
    await t.pumpAndSettle();
    expect(find.text('Tìm'), findsWidgets); // default vi, Search tab
    await t.tap(find.byTooltip('Thư viện'));
    await t.pumpAndSettle();
    expect(find.text('Thư viện'), findsWidgets);
    expect(find.byType(LibraryScreen), findsOneWidget);
  });

  testWidgets('Settings opens Logs and back returns to Settings', (t) async {
    PackageInfo.setMockInitialValues(
      appName: 'Flaive',
      packageName: 'test',
      version: '0.11.0',
      buildNumber: '23',
      buildSignature: '',
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          extensionsProvider.overrideWith(() => _FakeExtensionsController()),
          onboardingSeenProvider.overrideWith(() => _SeenOnboarding()),
        ],
        child: const MyApp(),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Cài đặt'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.text('Nhật ký'),
      300,
      scrollable: find.descendant(
        of: find.byType(SettingsScreen),
        matching: find.byType(Scrollable),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Nhật ký'));
    await t.pumpAndSettle();
    expect(find.byType(LogScreen), findsOneWidget);
    expect(await t.binding.handlePopRoute(), isTrue);
    await t.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  // Guards the invariant that a Settings sub-page always leaves Settings
  // beneath it, so system-back returns instead of closing the app. Note this
  // passes with both context.go() and context.push(), so it does not by itself
  // explain the on-device report of back exiting the app.
  testWidgets('back from a Settings sub-page returns to Settings', (t) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        extensionsProvider.overrideWith(() => _FakeExtensionsController()),
        onboardingSeenProvider.overrideWith(() => _SeenOnboarding()),
      ],
      child: const MyApp(),
    ));
    await t.pumpAndSettle();

    await t.tap(find.byTooltip('Cài đặt'));
    await t.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);

    await t.tap(find.text('Nguồn dự phòng'));
    await t.pumpAndSettle();
    expect(find.byType(FallbackSourcesScreen), findsOneWidget);
    expect(find.byType(SettingsScreen), findsNothing);

    // didPopRoute() is what the Android back gesture triggers. It must be
    // handled (true) rather than bubbling up to close the app (false).
    final popped = await t.binding.handlePopRoute();
    await t.pumpAndSettle();

    expect(popped, isTrue, reason: 'back must be consumed, not exit the app');
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.byType(FallbackSourcesScreen), findsNothing);
  });

}
