import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/providers/onboarding_provider.dart';
import 'package:lossless_music_download/providers/whats_new_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _RecordingStore extends WhatsNewStore {
  final flags = <bool?>[];

  @override
  Future<void> markSeen(String version) async {
    final prefs = await SharedPreferences.getInstance();
    flags.add(prefs.getBool('onboarding_seen'));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('onboardingSeenProvider', () {
    test('defaults to false', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(onboardingSeenProvider), false);
    });

    test('load reads a persisted true', () async {
      SharedPreferences.setMockInitialValues({'onboarding_seen': true});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(onboardingSeenProvider.notifier).load();
      expect(c.read(onboardingSeenProvider), true);
    });

    test('load defaults to false when the key is absent', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(onboardingSeenProvider.notifier).load();
      expect(c.read(onboardingSeenProvider), false);
    });

    test('complete flips the state and persists it', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer(
        overrides: [
          readAppVersionProvider.overrideWithValue(() async => '0.16.0'),
        ],
      );
      addTearDown(c.dispose);
      await c.read(onboardingSeenProvider.notifier).complete();
      expect(c.read(onboardingSeenProvider), true);
      final p = await SharedPreferences.getInstance();
      expect(p.getBool('onboarding_seen'), true);
      expect(p.getString('whats_new_last_seen'), '0.16.0');
    });

    test('complete marks the version before persisting onboarding', () async {
      SharedPreferences.setMockInitialValues({});
      final store = _RecordingStore();
      final c = ProviderContainer(
        overrides: [
          readAppVersionProvider.overrideWithValue(() async => '0.16.0'),
          whatsNewStoreProvider.overrideWithValue(store),
        ],
      );
      addTearDown(c.dispose);

      await c.read(onboardingSeenProvider.notifier).complete();
      expect(store.flags, [null]);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('onboarding_seen'), isTrue);
    });

    test('complete persists onboarding when version lookup fails', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer(
        overrides: [
          readAppVersionProvider.overrideWithValue(
            () async => throw StateError('version unavailable'),
          ),
        ],
      );
      addTearDown(c.dispose);

      await c.read(onboardingSeenProvider.notifier).complete();
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('onboarding_seen'), isTrue);
      expect(prefs.getString('whats_new_last_seen'), isNull);
    });
  });

  group('onboardingRedirect', () {
    test('unseen user is sent to onboarding', () {
      expect(
        onboardingRedirect(seen: false, location: '/search'),
        kOnboardingPath,
      );
    });

    test('unseen user already on onboarding stays', () {
      expect(
        onboardingRedirect(seen: false, location: kOnboardingPath),
        isNull,
      );
    });

    test('finished user still on onboarding is sent onward', () {
      expect(
        onboardingRedirect(seen: true, location: kOnboardingPath),
        kPostOnboardingPath,
      );
    });

    test('finished user elsewhere stays', () {
      expect(onboardingRedirect(seen: true, location: '/library'), isNull);
    });
  });
}
