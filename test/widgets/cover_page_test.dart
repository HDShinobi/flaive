import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/cover_page.dart';

void main() {
  testWidgets('the bar takes over the title as the header leaves', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(),
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => Scaffold(
                  body: CoverPage(
                    title: 'Album',
                    lead: const LeadTitle('Album'),
                    slivers: [
                      SliverList.builder(
                        itemCount: 40,
                        itemBuilder: (_, i) => ListTile(title: Text('Song $i')),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    // Read out once: the bar has no title of its own yet.
    expect(find.text('Album'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.text('Album').hitTestable(), findsOneWidget);
    expect(tester.getTopLeft(find.text('Album').hitTestable()).dy, lessThan(56));

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Open'), findsOneWidget);
  });
}
