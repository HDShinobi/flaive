import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/whats_new.dart';
import 'package:lossless_music_download/providers/whats_new_provider.dart';
import 'package:lossless_music_download/services/app_log.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/whats_new_picture.dart';
import 'package:lossless_music_download/widgets/whats_new_sheet.dart';

class _Store extends WhatsNewStore {
  final seen = <String>[];

  @override
  Future<void> markSeen(String version) async => seen.add(version);
}

class _ThrowingStore extends _Store {
  @override
  Future<void> markSeen(String version) async =>
      throw StateError('write failed');
}

void main() {
  final entry = whatsNewEntries.singleWhere((e) => e.version == '0.16.0');
  final sheet = find.byType(WhatsNewSheet);
  final picture = find.byType(WhatsNewPictureView);
  final done = find.text('Xong');
  const fixes = 'Sửa lỗi và chạy ổn định hơn.';

  void setViewSize(WidgetTester tester, Size size) {
    tester.view.physicalSize = size * tester.view.devicePixelRatio;
    addTearDown(tester.view.resetPhysicalSize);
  }

  Future<_Store> open(
    WidgetTester tester, {
    String locale = 'vi',
    double scale = 1,
    WhatsNewEntry? custom,
    _Store? overrideStore,
  }) async {
    final store = overrideStore ?? _Store();
    final nav = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [whatsNewStoreProvider.overrideWithValue(store)],
        child: MaterialApp(
          navigatorKey: nav,
          theme: appTheme(),
          locale: Locale(locale),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: const Scaffold(),
        ),
      ),
    );
    nav.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: Center(
            child: Consumer(
              builder: (context, ref, _) => TextButton(
                onPressed: () => showWhatsNew(context, ref, custom ?? entry),
                child: const Text('Host'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Host'));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
    return store;
  }

  testWidgets('each feature sits in its own frame inside 16 px margins', (
    tester,
  ) async {
    await open(tester);
    final bounds = tester.getRect(sheet);
    final t = AppLocalizations.of(tester.element(sheet));
    Finder frameOf(String body) => find
        .ancestor(of: find.text(body), matching: find.byType(Container))
        .first;
    for (final body in [t.whatsNewImportBody, t.whatsNewTagsBody]) {
      final frame = tester.widget<Container>(frameOf(body));
      final decoration = frame.decoration! as BoxDecoration;
      expect(decoration.color, isNotNull);
      expect(decoration.border, isNotNull);
    }
    final first = tester.getRect(frameOf(t.whatsNewImportBody));
    final second = tester.getRect(frameOf(t.whatsNewTagsBody));
    for (final rect in [first, second, tester.getRect(find.byType(FilledButton))]) {
      expect(rect.left - bounds.left, 16);
      expect(bounds.right - rect.right, 16);
    }
    expect(second.top - first.bottom, 16);
    for (final (frame, title, index) in [
      (first, t.whatsNewImportTitle, 0),
      (second, t.whatsNewTagsTitle, 1),
    ]) {
      for (final child in [find.text(title), picture.at(index)]) {
        final rect = tester.getRect(child);
        expect(frame.contains(rect.topLeft), isTrue);
        expect(frame.contains(rect.bottomRight), isTrue);
      }
    }
  });

  testWidgets('failed markSeen logs a warning after dismissal', (tester) async {
    await open(tester, overrideStore: _ThrowingStore());
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(tester.takeException(), isNull);
    final log = AppLog.instance.entries.last;
    expect(log.level, LogLevel.warning);
    expect(log.tag, 'WhatsNew');
    expect(log.message, contains(entry.version));
  });

  for (final action in ['done', 'drag', 'back', 'barrier', 'double tap']) {
    testWidgets('$action closes only the sheet and records once', (
      tester,
    ) async {
      final store = await open(tester);
      expect(store.seen, isEmpty);
      switch (action) {
        case 'done':
        case 'double tap':
          await tester.tap(done);
          if (action == 'double tap') {
            await tester.tapAt(tester.getCenter(done));
          }
        case 'drag':
          await tester.dragFrom(
            tester.getRect(find.byType(BottomSheet)).topCenter +
                const Offset(0, 16),
            const Offset(0, 450),
          );
        case 'back':
          await tester.binding.handlePopRoute();
        case 'barrier':
          await tester.tapAt(const Offset(5, 5));
      }
      await tester.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(find.text('Host'), findsOneWidget);
      expect(store.seen, ['0.16.0']);
    });
  }

  testWidgets('picture ignores taps, semantics and scaling', (tester) async {
    final store = await open(tester, scale: 2);
    final track = find.text('Blue Hour');
    await tester.ensureVisible(track);
    await tester.pumpAndSettle();
    expect(
      MediaQuery.textScalerOf(tester.element(track)),
      TextScaler.noScaling,
    );
    expect(find.semantics.byLabel(RegExp('Blue Hour')), findsNothing);
    await tester.tapAt(tester.getCenter(track));
    await tester.pumpAndSettle();
    expect(done, findsOneWidget);
    expect(store.seen, isEmpty);
  });

  for (final locale in ['vi', 'en']) {
    for (final size in [const Size(320, 568), const Size(640, 360)]) {
      testWidgets('$locale $size keeps actions reachable at 2x', (
        tester,
      ) async {
        setViewSize(tester, size);
        await open(tester, locale: locale, scale: 2);
        final t = AppLocalizations.of(tester.element(sheet));
        expect(tester.takeException(), isNull);
        final button = find.text(t.whatsNewDone).hitTestable();
        expect(button, findsOneWidget);
        final buttonPosition = tester.getCenter(button);
        expect(
          tester.getSize(find.byType(BottomSheet)).height,
          closeTo(size.height * 0.92, 0.01),
        );
        final line = find.text(t.whatsNewFixes);
        expect(line.hitTestable(), findsNothing);
        await tester.ensureVisible(line);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(line.hitTestable(), findsOneWidget);
        expect(tester.getCenter(button), buttonPosition);
        expect(button, findsOneWidget);
      });
    }
  }

  testWidgets('single text card starts with Done', (tester) async {
    final card = entry.cards.first;
    await open(
      tester,
      custom: WhatsNewEntry(
        version: entry.version,
        cards: [
          WhatsNewCard(
            icon: card.icon,
            title: card.title,
            body: card.body,
            picture: null,
          ),
        ],
      ),
    );
    expect(done, findsOneWidget);
    expect(picture, findsNothing);
  });

  for (final locale in ['vi', 'en']) {
    testWidgets('1.0.0 fits a small phone with large text ($locale)', (
      tester,
    ) async {
      setViewSize(tester, const Size(320, 640));
      await open(
        tester,
        locale: locale,
        scale: 1.5,
        custom: whatsNewEntries.singleWhere((e) => e.version == '1.0.0'),
      );
      expect(find.text('FLAIVE 1.0.0'), findsOneWidget);
      expect(picture, findsNWidgets(2));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('0.16.0 fits on one page in vertical order', (tester) async {
    // Ahem wraps the release copy and picture labels onto extra lines. Loaded
    // fonts stay registered, so keep this test last in the file.
    await tester.runAsync(() async {
      final sdk = Platform.environment['FLUTTER_ROOT']!;
      final roboto = File(
        '$sdk/bin/cache/artifacts/material_fonts/Roboto-Regular.ttf',
      );
      final body = FontLoader('Roboto')
        ..addFont(roboto.readAsBytes().then(ByteData.sublistView));
      final mono = FontLoader('JetBrainsMono')
        ..addFont(rootBundle.load('assets/fonts/JetBrainsMono-Regular.ttf'));
      await body.load();
      await mono.load();
    });
    const size = Size(411, 915);
    setViewSize(tester, size);
    // Status bar and gesture bar of a real phone, in logical pixels.
    final ratio = tester.view.devicePixelRatio;
    final insets = FakeViewPadding(top: 52 * ratio, bottom: 24 * ratio);
    addTearDown(tester.view.reset);
    tester.view.padding = insets;
    tester.view.viewPadding = insets;
    await open(tester);
    expect(find.byType(PageView), findsNothing);
    expect(find.text('Tiếp theo'), findsNothing);
    expect(find.text('FLAIVE 0.16.0'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Có gì mới')),
      isSemantics(isHeader: true),
    );
    expect(picture, findsNWidgets(2));
    final t = AppLocalizations.of(tester.element(sheet));
    final ordered = [
      find.text(t.whatsNewImportTitle),
      find.text(t.whatsNewImportBody),
      picture.first,
      find.text(t.whatsNewTagsTitle),
      find.text(t.whatsNewTagsBody),
      picture.last,
      find.text(fixes),
      find.byType(FilledButton),
    ];
    final positions = ordered.map((f) => tester.getTopLeft(f).dy).toList();
    for (var i = 1; i < positions.length; i++) {
      expect(positions[i], greaterThan(positions[i - 1]));
    }
    final scroll = find.descendant(
      of: sheet,
      matching: find.byType(Scrollable),
    );
    expect(tester.state<ScrollableState>(scroll).position.maxScrollExtent, 0);
    expect(
      tester.getSize(find.byType(BottomSheet)).height,
      lessThan(size.height * 0.92),
    );
  });
}
