import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/widgets/cover_art.dart';

/// Fictional covers made for this project. Use [sampleCover] wherever a widget
/// takes a cover url, after calling [useSampleCovers] in `setUp`.
String sampleCover(int number) => 'https://sample.invalid/$number.jpg';

void useSampleCovers() {
  debugCoverProvider = (source) {
    final name = Uri.parse(source).pathSegments.last;
    return MemoryImage(File('test/fixtures/covers/$name').readAsBytesSync());
  };
  addTearDown(() => debugCoverProvider = null);
}

/// Decodes every picture on screen, which a fake-async test never does alone.
Future<void> loadCovers(WidgetTester tester) async {
  await tester.runAsync(() async {
    for (final element in find.byType(Image, skipOffstage: false).evaluate()) {
      await precacheImage((element.widget as Image).image, element);
    }
  });
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}
