import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/util/launch_sequence.dart';

void main() {
  const order = ['link', 'whatsNew', 'notifications', 'update'];
  late List<String> calls;
  setUp(() => calls = []);

  Future<void> launch({
    bool linked = false,
    String? fail,
    Future<void>? sheet,
  }) {
    Future<void> step(String name) async {
      calls.add(name);
      if (fail == name) throw StateError(name);
      if (name == 'whatsNew') await sheet;
    }

    return runLaunchSequence(
      openedFromLink: () async {
        await step('link');
        return linked;
      },
      showWhatsNew: () => step('whatsNew'),
      requestNotifications: () => step('notifications'),
      checkForUpdate: () => step('update'),
    );
  }

  test('runs prompts in launch order', () async {
    await launch();
    expect(calls, order);
  });

  test('waits for dismissal before permissions and updates', () async {
    final sheet = Completer<void>();
    final done = launch(sheet: sheet.future);
    await Future<void>.delayed(Duration.zero);
    expect(calls, ['link', 'whatsNew']);
    sheet.complete();
    await done;
    expect(calls, order);
  });

  test('a link skips only the sheet', () async {
    await launch(linked: true);
    expect(calls, ['link', 'notifications', 'update']);
  });

  for (final name in order) {
    test('completes all steps despite failure in $name', () async {
      await launch(fail: name);
      expect(calls, order);
    });
  }
}
