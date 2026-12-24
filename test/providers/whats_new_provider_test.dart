import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/providers/whats_new_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('store remembers the last seen version', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final store = c.read(whatsNewStoreProvider);

    expect(await store.lastSeen(), isNull);
    await store.markSeen('0.16.0');
    expect(await store.lastSeen(), '0.16.0');
  });

  test('launch can be claimed only once per container', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);

    expect(c.read(whatsNewLaunchClaimProvider).claim(), isTrue);
    expect(c.read(whatsNewLaunchClaimProvider).claim(), isFalse);
  });
}
