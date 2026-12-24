import 'package:flutter/material.dart';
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
  final next = find.text('Tiếp theo');
  final done = find.text('Xong');
  final dots = find.descendant(
    of: sheet,
    matching: find.byWidgetPredicate(
      (w) =>
          w is Container &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).shape == BoxShape.circle,
    ),
  );
  const fixes = 'Sửa lỗi và chạy ổn định hơn.';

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

  testWidgets('sheet content has 16 logical pixels on each side', (
    tester,
  ) async {
    await open(tester);
    final bounds = tester.getRect(sheet);
    final t = AppLocalizations.of(tester.element(sheet));
    for (final child in [
      find.text(t.whatsNewImportBody),
      find.byType(FilledButton),
    ]) {
      final rect = tester.getRect(child);
      expect(rect.left - bounds.left, 16);
      expect(bounds.right - rect.right, 16);
    }
  });

  testWidgets('Next during animation stops on card two of three', (
    tester,
  ) async {
    final store = await open(
      tester,
      custom: WhatsNewEntry(
        version: entry.version,
        cards: [...entry.cards, entry.cards.first],
      ),
    );
    await tester.tap(next);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Chọn tag khi tải'), findsOneWidget);
    expect(next, findsOneWidget);
    expect(store.seen, isEmpty);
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

  testWidgets('shows body before illustration and fixes only on last page', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('FLAIVE 0.16.0'), findsOneWidget);
    expect(
      tester.getSemantics(find.text('Có gì mới')),
      isSemantics(isHeader: true),
    );
    expect(find.semantics.byValue('Trang 1/2'), findsOneWidget);
    expect(dots, findsNWidgets(2));
    expect(find.text('Nhập nhạc từ link'), findsOneWidget);
    expect(next, findsOneWidget);
    expect(done, findsNothing);
    expect(find.text(fixes), findsNothing);
    final t = AppLocalizations.of(tester.element(sheet));
    expect(
      tester.getTopLeft(find.text(t.whatsNewImportBody)).dy,
      lessThan(tester.getTopLeft(picture).dy),
    );
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Chọn tag khi tải'), findsOneWidget);
    expect(find.semantics.byValue('Trang 2/2'), findsOneWidget);
    expect(find.text(fixes), findsOneWidget);
    expect(done, findsOneWidget);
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
          await tester.tap(next);
          await tester.pumpAndSettle();
          expect(find.text('Chọn tag khi tải'), findsOneWidget);
          expect(store.seen, isEmpty);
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
    expect(next, findsOneWidget);
    expect(store.seen, isEmpty);
  });

  for (final locale in ['vi', 'en']) {
    for (final size in [const Size(320, 568), const Size(640, 360)]) {
      testWidgets('$locale $size keeps actions reachable at 2x', (
        tester,
      ) async {
        await tester.binding.setSurfaceSize(size);
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await open(tester, locale: locale, scale: 2);
        final t = AppLocalizations.of(tester.element(sheet));
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(t.whatsNewNext).hitTestable());
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(find.text(t.whatsNewDone).hitTestable(), findsOneWidget);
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
    expect(dots, findsNothing);
  });
}
