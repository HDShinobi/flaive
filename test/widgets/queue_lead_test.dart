import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/screens/queue_screen.dart';
import 'package:lossless_music_download/widgets/queue_item.dart';
import 'package:lossless_music_download/widgets/queue_lead.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/demo_phone.dart';
import '../helpers/sample_covers.dart';

void main() {
  testWidgets('the running download leads, once, with its real numbers', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    useSampleCovers();
    // Tall enough to build the whole queue.
    tester.view.physicalSize = const Size(390, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      demoPhone(const QueueScreen(), size: const Size(390, 1600)),
    );
    await tester.pump(const Duration(milliseconds: 400));

    // Second in the queue, first on the page.
    final lead = find.byType(QueueLead);
    expect(lead, findsOneWidget);
    expect(find.text('Đèn Đường Số 9'), findsOneWidget);
    expect(
      tester.getTopLeft(lead).dy,
      lessThan(tester.getTopLeft(find.text('Phím Cũ')).dy),
    );
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('17,3 / 27,1 MB'), findsOneWidget);
    // Every other entry keeps a row, the second download included.
    expect(find.byType(QueueItem), findsNWidgets(5));
  });
}
