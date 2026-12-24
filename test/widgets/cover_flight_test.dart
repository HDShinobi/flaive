import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/cover_art.dart';
import 'package:lossless_music_download/widgets/cover_lead.dart';
import 'package:lossless_music_download/widgets/cover_page.dart';

import '../helpers/sample_covers.dart';

void main() {
  setUp(useSampleCovers);

  testWidgets('the list cover stays visible while it flies to the page', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: CoverLead(
                        url: sampleCover(1),
                        heroTag: 'cover',
                        artSpace: 200,
                        child: const SizedBox(height: 120),
                      ),
                    ),
                  ),
                ),
                child: Hero(
                  tag: 'cover',
                  child: CoverArt(url: sampleCover(1), size: 56, radius: 12),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await loadCovers(tester);

    await tester.tap(find.byType(CoverArt));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));

    // The page decodes its own, larger picture, which is not ready yet.
    final flying = tester.widgetList<CoverArt>(find.byType(CoverArt)).toList();
    expect(
      flying.map((cover) => cover.size),
      containsAllInOrder(<double?>[56, null]),
      reason: 'the loaded list cover must lie under the page cover',
    );
    expect(flying.last.quiet, isTrue);

    // Landed, and the larger picture is still not decoded in this test.
    await tester.pumpAndSettle();
    final landed = tester.widgetList<CoverArt>(find.byType(CoverArt)).toList();
    expect(landed.map((cover) => cover.decodeWidth), [56, 800]);
    expect(landed.first.radius, 0);
    expect(landed.last.quiet, isTrue);
  });

  test('only a T, V or F before ì or ĩ is opened up', () {
    const style = TextStyle(fontSize: 40, letterSpacing: -1);
    expect(accentSafeSpan('Thư viện', style).children, isNull);
    final span = accentSafeSpan('Tìm Vì Em', style);
    expect(span.toPlainText(), 'Tìm Vì Em');
    expect(
      [
        for (final part in span.children!.cast<TextSpan>())
          if (part.style != null) part.text,
      ],
      ['T', 'V'],
    );
  });
}
