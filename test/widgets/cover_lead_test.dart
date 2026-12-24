import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/cover_lead.dart';

double _contrastOnWhiteCover(Color text, double shade) {
  final ground = Color.alphaBlend(kGround.withValues(alpha: shade), Colors.white);
  return (text.computeLuminance() + 0.05) / (ground.computeLuminance() + 0.05);
}

void main() {
  final scheme = appTheme().colorScheme;

  test('text on a pure white cover keeps 4.5:1 from its first line down', () {
    const top = 260.0, solid = 460.0;
    for (var y = top; y <= solid; y += 5) {
      final shade = coverShadeAt(y, textTop: top, solidFrom: solid);
      expect(_contrastOnWhiteCover(scheme.onSurface, shade), greaterThan(4.5));
      expect(
        _contrastOnWhiteCover(const Color(0xFFC3C8CE), shade),
        greaterThan(4.5),
      );
    }
    expect(coverShadeAt(solid, textTop: top, solidFrom: solid), 1);
  });

  test('a page title held over a white cover keeps 4.5:1', () {
    for (var y = 0.0; y <= 96; y += 8) {
      final shade = coverShadeAt(
        y,
        textTop: 300,
        solidFrom: 480,
        topShade: kTextShade,
        topHold: 96,
      );
      expect(_contrastOnWhiteCover(scheme.onSurface, shade), greaterThan(4.5));
    }
  });

  test('status bar icons keep 3:1 on a white cover, and the art stays clear', () {
    final bar = coverShadeAt(0, textTop: 300, solidFrom: 480);
    expect(_contrastOnWhiteCover(Colors.white, bar), greaterThan(3));
    expect(
      coverShadeAt(140, textTop: 300, solidFrom: 480),
      lessThan(0.05),
    );
  });
}
