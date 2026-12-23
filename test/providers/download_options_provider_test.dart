import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lossless_music_download/providers/download_options_provider.dart';

void main() {
  test('folder rules restore exact keys and react to validated edits', () async {
    SharedPreferences.setMockInitialValues({
      'use_album_artist_for_folders': false, 'use_primary_artist_only': true,
      'filter_contributing_artists_in_album_artist': true, 'separate_singles': true,
      'album_folder_structure': 'artist_year_album',
      'single_filename_template': '{title} - {artist}',
      'create_playlist_folder': true,
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(folderRulesReadyProvider.future);
    final rules = c.read(folderRulesProvider);
    expect(rules.useAlbumArtistForFolders, false);
    expect(rules.usePrimaryArtistOnly, true);
    expect(rules.filterContributingArtistsInAlbumArtist, true);
    expect(rules.separateSingles, true);
    expect(rules.createPlaylistFolder, true);
    expect(rules.albumFolderStructure, 'artist_year_album');
    expect(rules.singleFilenameTemplate, '{title} - {artist}');
    await c.read(albumFolderStructureProvider.notifier).set('bad');
    await c.read(singleFilenameTemplateProvider.notifier).set('../{title}');
    expect(c.read(folderRulesProvider).albumFolderStructure, 'artist_year_album');
    expect(c.read(folderRulesProvider).singleFilenameTemplate, '{title} - {artist}');
    await c.read(separateSinglesProvider.notifier).set(false);
    expect(c.read(folderRulesProvider).separateSingles, false);
    expect((await SharedPreferences.getInstance()).getBool('separate_singles'), false);
  });
  test('playlist folder defaults off and persists opt in', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    expect(c.read(createPlaylistFolderProvider), false);
    await c.read(createPlaylistFolderProvider.notifier).set(true);
    c.dispose();
    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    await restored.read(folderRulesReadyProvider.future);
    expect(restored.read(folderRulesProvider).createPlaylistFolder, true);
  });
  test('auto conversion prefs persist all options before payload construction', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    expect(c.read(autoConvertDownloadsProvider), false);
    expect(c.read(autoConvertFormatProvider), 'flac');
    expect(c.read(autoConvertBitrateProvider), '320k');
    expect(c.read(autoConvertMaxBitDepthProvider), 16);
    expect(c.read(autoConvertMaxSampleRateProvider), 48000);
    await c.read(autoConvertDownloadsProvider.notifier).set(true);
    await c.read(autoConvertFormatProvider.notifier).set('alac');
    await c.read(autoConvertBitrateProvider.notifier).set('192k');
    await c.read(autoConvertMaxBitDepthProvider.notifier).set(24);
    await c.read(autoConvertMaxSampleRateProvider.notifier).set(0);
    c.dispose();
    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    await Future.wait([
      restored.read(autoConvertDownloadsProvider.notifier).ready,
      restored.read(autoConvertFormatProvider.notifier).ready,
      restored.read(autoConvertBitrateProvider.notifier).ready,
      restored.read(autoConvertMaxBitDepthProvider.notifier).ready,
      restored.read(autoConvertMaxSampleRateProvider.notifier).ready,
    ]);
    expect(restored.read(autoConvertDownloadsProvider), true);
    expect(restored.read(autoConvertFormatProvider), 'alac');
    expect(restored.read(autoConvertBitrateProvider), '192k');
    expect(restored.read(autoConvertMaxBitDepthProvider), 24);
    expect(restored.read(autoConvertMaxSampleRateProvider), 0);
    await restored.read(autoConvertFormatProvider.notifier).set('bad');
    await restored.read(autoConvertMaxSampleRateProvider.notifier).set(123);
    expect(restored.read(autoConvertFormatProvider), 'alac');
    expect(restored.read(autoConvertMaxSampleRateProvider), 0);
  });
  test('fake hi-res preference defaults off and persists opt in', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    expect(c.read(redownloadFakeHiResProvider), false);
    await c.read(redownloadFakeHiResProvider.notifier).set(true);
    c.dispose();
    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    await restored.read(redownloadFakeHiResProvider.notifier).ready;
    expect(restored.read(redownloadFakeHiResProvider), true);
    expect((await SharedPreferences.getInstance()).getBool('redownload_fake_hires'), true);
  });
  test('worker settings default to sequential and any network; persist and clamp', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    expect(c.read(simultaneousDownloadsProvider), 1);
    expect(c.read(wifiOnlyProvider), false);
    await c.read(simultaneousDownloadsProvider.notifier).set(3);
    await c.read(wifiOnlyProvider.notifier).set(true);
    c.dispose();
    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    restored.read(simultaneousDownloadsProvider);
    restored.read(wifiOnlyProvider);
    await Future<void>.delayed(Duration.zero);
    expect(restored.read(simultaneousDownloadsProvider), 3);
    expect(restored.read(wifiOnlyProvider), true);
    await restored.read(simultaneousDownloadsProvider.notifier).set(99);
    expect(restored.read(simultaneousDownloadsProvider), 3);
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('formatting preferences persist and reject invalid edits', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(filenameTemplateProvider), '');
    expect(c.read(albumFolderTemplateProvider), '');
    expect(c.read(artistTagModeProvider), 'joined');
    expect(c.read(metadataSeparatorsProvider).isDefault, true);
    await c.read(filenameTemplateProvider.notifier).set('{track}. {title}');
    await c.read(filenameTemplateProvider.notifier).set('{oops}');
    await c.read(albumFolderTemplateProvider.notifier).set('{album} ({year})');
    await c.read(artistTagModeProvider.notifier).set('primary');
    await c.read(metadataSeparatorsProvider.notifier).setField('artist', '; ');
    await c.read(metadataSeparatorsProvider.notifier).setField('genre', ' / ');
    await c.read(metadataSeparatorsProvider.notifier).setField('artist', '\n');
    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    restored.read(filenameTemplateProvider);
    restored.read(albumFolderTemplateProvider);
    restored.read(artistTagModeProvider);
    restored.read(metadataSeparatorsProvider);
    await Future<void>.delayed(Duration.zero);
    expect(restored.read(filenameTemplateProvider), '{track}. {title}');
    expect(restored.read(albumFolderTemplateProvider), '{album} ({year})');
    expect(restored.read(artistTagModeProvider), 'primary');
    expect(restored.read(metadataSeparatorsProvider).artist, '; ');
    expect(restored.read(metadataSeparatorsProvider).genre, ' / ');
  });

  test('excluded tags persist, ignore unknown keys and keep saved ones', () async {
    SharedPreferences.setMockInitialValues({
      'excluded_download_tags': ['genre', 'title'],
    });
    final c = ProviderContainer();
    addTearDown(c.dispose);
    // No wait: a tap before the saved value loads keeps the saved tags.
    final notifier = c.read(excludedDownloadTagsProvider.notifier);
    await notifier.setExcluded('upc', true);
    await notifier.setExcluded('artist', true);
    expect(c.read(excludedDownloadTagsProvider), {'genre', 'upc'});
    await notifier.setExcluded('genre', false);

    final restored = ProviderContainer();
    addTearDown(restored.dispose);
    await restored.read(excludedDownloadTagsProvider.notifier).ready;
    expect(restored.read(excludedDownloadTagsProvider), {'upc'});
  });

  group('askBeforeDownloadProvider', () {
    test('default state is true', () {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(askBeforeDownloadProvider), isTrue);
    });

    test('set(true) updates state to true', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(askBeforeDownloadProvider.notifier).set(true);

      expect(container.read(askBeforeDownloadProvider), isTrue);
    });

    test('set(true) persists to SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(askBeforeDownloadProvider.notifier).set(true);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('ask_before_download'), isTrue);
    });

    test('set(false) updates state to false', () async {
      SharedPreferences.setMockInitialValues({'ask_before_download': true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(askBeforeDownloadProvider.notifier).set(false);

      expect(container.read(askBeforeDownloadProvider), isFalse);
    });

    test('load() reads persisted value from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({'ask_before_download': true});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(askBeforeDownloadProvider.notifier).load();

      expect(container.read(askBeforeDownloadProvider), isTrue);
    });

    test('load() defaults to true when no prefs key exists', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(askBeforeDownloadProvider.notifier).load();

      expect(container.read(askBeforeDownloadProvider), isTrue);
    });
  });

  group('autoFallbackProvider', () {
    test('default state is true', () {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(container.read(autoFallbackProvider), isTrue);
    });

    test('set(false) updates state and persists', () async {
      SharedPreferences.setMockInitialValues({});
      final container = ProviderContainer();
      addTearDown(container.dispose);
      await container.read(autoFallbackProvider.notifier).set(false);
      expect(container.read(autoFallbackProvider), isFalse);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('auto_fallback'), isFalse);
    });
  });

  group('writeLrcSidecarProvider', () {
    test('default is false', () {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(writeLrcSidecarProvider), isFalse);
    });
  });
}
