import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/providers/download_options_provider.dart';
import 'package:lossless_music_download/screens/download_file_settings_screen.dart';

void main() {
  testWidgets('folder controls and single editor use saved rules in previews', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'separate_singles': true,
      'album_folder_structure': 'artist_album_singles',
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(folderRulesReadyProvider.future);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: const DownloadFileSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final cover = find.widgetWithText(SwitchListTile, 'Save album cover as folder.jpg');
    expect(tester.widget<SwitchListTile>(cover).value, isFalse);
    await tester.tap(cover);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(cover).value, isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getBool('save_folder_cover'), isTrue);
    expect(find.text('Use album artist for folders'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Single filename template'), 200);
    await tester.ensureVisible(find.widgetWithText(ListTile, 'Single filename template'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Single filename template'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '{title} - {artist}');
    await tester.pump();
    expect(
      find.textContaining(
        'Sample Artist/Singles/Sample Song - Sample Artist.flac',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      c.read(folderRulesProvider).singleFilenameTemplate,
      '{title} - {artist}',
    );
    expect(tester.takeException(), isNull);
  });
  testWidgets('tag switches exclude tags and lock when tagging is off', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: const DownloadFileSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final genre = find.widgetWithText(SwitchListTile, 'Genre');
    await tester.scrollUntilVisible(genre, 200);
    await tester.ensureVisible(genre);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(genre).value, isTrue);
    await tester.tap(genre);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(genre).value, isFalse);
    expect(c.read(excludedDownloadTagsProvider), {'genre'});
    await c.read(embedMetadataProvider.notifier).set(false);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(genre).onChanged, isNull);
    expect(c.read(excludedDownloadTagsProvider), {'genre'});
  });
  testWidgets('template editor previews drafts and never saves invalid input', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: const DownloadFileSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filename template'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '{unknown}');
    await tester.pump();
    expect(find.textContaining('Use supported placeholders'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(c.read(filenameTemplateProvider), '');
    await tester.enterText(find.byType(TextField), '{track}. {title}');
    await tester.pump();
    expect(find.textContaining('03. Sample Song.flac'), findsWidgets);
    expect(find.textContaining('2-03. Sample Song.flac'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(c.read(filenameTemplateProvider), '{track}. {title}');
    expect(tester.takeException(), isNull);
  });
}
