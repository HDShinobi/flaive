import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/wave_progress.dart';

Widget _wrap(Widget child, {bool still = false}) => MaterialApp(
  theme: appTheme(),
  home: MediaQuery(
    data: MediaQueryData(disableAnimations: still),
    child: Scaffold(body: child),
  ),
);

void main() {
  testWidgets('says how far the download is', (tester) async {
    await tester.pumpWidget(_wrap(const WaveProgress(value: 0.64)));
    expect(
      tester.getSemantics(find.byType(WaveProgress)),
      matchesSemantics(value: '64%'),
    );
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('sweeps while the amount is unknown, then settles', (tester) async {
    await tester.pumpWidget(_wrap(const WaveProgress(value: null)));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(_wrap(const WaveProgress(value: 0.1)));
    // Fails with a timeout while the sweep is still repeating.
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('stays still when animations are off', (tester) async {
    await tester.pumpWidget(_wrap(const WaveProgress(value: null), still: true));
    expect(tester.hasRunningAnimations, isFalse);
  });
}
