import 'auto_convert_settings_screen.dart';
import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';
import '../widgets/brand_mark.dart';
import '../models/installed_extension.dart';
import '../models/whats_new.dart';
import '../providers/download_dir_provider.dart';
import '../providers/download_options_provider.dart';
import '../providers/extensions_provider.dart';
import '../providers/home_feed_provider.dart';
import '../providers/whats_new_provider.dart';
import '../services/download_paths.dart';
import '../services/update_checker.dart';
import '../theme/app_tokens.dart';
import '../widgets/update_dialog.dart';
import '../widgets/whats_new_sheet.dart';
import 'download_file_settings_screen.dart';
import 'lyrics_settings_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  /// Manually checks GitHub for a newer release: shows the update dialog if one
  /// exists, otherwise a brief "up to date" confirmation.
  Future<void> _checkForUpdates(BuildContext context) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(SnackBar(content: Text(t.updateChecking)));
    final info = await UpdateChecker().checkForUpdate();
    if (!context.mounted) return;
    if (info == null) {
      messenger.showSnackBar(SnackBar(content: Text(t.updateUpToDate)));
      return;
    }
    await showUpdateDialog(context, info);
  }

  /// Requests the right storage permission for the OS version (legacy storage
  /// on Android 9–10, All-Files-Access on 11+), opens the system directory
  /// picker, and persists the chosen real filesystem path as the download
  /// folder. No-ops if the user cancels or denies permission.
  Future<void> _pickDownloadFolder(BuildContext context, WidgetRef ref) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);

    if (Platform.isAndroid) {
      // MANAGE_EXTERNAL_STORAGE ("All files access") only exists on Android 11+
      // (API 30). On 9–10 we must request the legacy WRITE_EXTERNAL_STORAGE
      // runtime permission instead, otherwise the request never resolves and
      // the picker keeps asking forever.
      final sdkInt = (await DeviceInfoPlugin().androidInfo).version.sdkInt;
      final permission = sdkInt >= 30
          ? Permission.manageExternalStorage
          : Permission.storage;

      var status = await permission.status;
      if (!status.isGranted) {
        status = await permission.request();
      }
      if (!status.isGranted) {
        if (!context.mounted) return;
        final open = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(t.settingStoragePermissionTitle),
            content: Text(t.settingStoragePermissionBody),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(t.commonCancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(t.settingStoragePermissionOpen),
              ),
            ],
          ),
        );
        if (open == true) await openAppSettings();
        return;
      }
    }

    final picked = await FilePicker.platform.getDirectoryPath();
    if (picked == null || picked.isEmpty) return; // cancelled
    final path = normalizePickedDirectory(picked);
    if (path == null) {
      messenger.showSnackBar(
        SnackBar(content: Text(t.settingStoragePermissionBody)),
      );
      return;
    }
    await ref.read(downloadDirControllerProvider.notifier).setDirectory(path);
    messenger.showSnackBar(
      SnackBar(content: Text(t.settingDownloadFolderUpdated)),
    );
  }

  /// Resolves the label shown on the "Nguồn gợi ý" tile for the current
  /// [source] selection, falling back to the auto label if the previously
  /// selected extension is no longer capable (removed/disabled).
  String _homeFeedSourceLabel(
    AppLocalizations t,
    String? source,
    List<InstalledExtension> capable,
  ) {
    if (source == homeFeedSourceOff) return t.homeFeedSourceOffLabel;
    if (source == null || source.isEmpty) return t.homeFeedSourceAuto;
    final ext = capable.where((e) => e.id == source).firstOrNull;
    return ext?.displayName ?? t.homeFeedSourceAuto;
  }

  Future<void> _showHomeFeedSourceChooser(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations t,
    String? current,
    List<InstalledExtension> capable,
  ) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(t.homeFeedSourceTitle),
        children: [
          RadioGroup<String?>(
            groupValue: current,
            onChanged: (v) {
              ref.read(homeFeedSourceProvider.notifier).set(v);
              Navigator.pop(ctx);
            },
            child: Column(
              children: [
                RadioListTile<String?>(
                  title: Text(t.homeFeedSourceAuto),
                  value: null,
                ),
                for (final ext in capable)
                  RadioListTile<String?>(
                    title: Text(ext.displayName),
                    value: ext.id,
                  ),
                RadioListTile<String?>(
                  title: Text(t.homeFeedSourceOffLabel),
                  value: homeFeedSourceOff,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final askBefore = ref.watch(askBeforeDownloadProvider);
    final embedMeta = ref.watch(embedMetadataProvider);
    final folderLayout = ref.watch(folderOrganizationProvider);
    final embedCover = ref.watch(embedCoverProvider);
    final folderAsync = ref.watch(downloadDirProvider);
    final homeFeedSource = ref.watch(homeFeedSourceProvider);
    final extensions = ref.watch(extensionsProvider).value ?? const [];
    final homeFeedCapable = extensions
        .where((e) => e.enabled && e.hasHomeFeed)
        .toList();

    return Scaffold(
      appBar: AppBar(title: Text(t.tabSettings, style: AppText.pageTitle)),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.page,
          0,
          AppSpace.page,
          AppSpace.xl + context.bottomInset,
        ),
        children: [
          _SettingsGroup(
            title: t.settingsGroupSources,
            children: [
              // Sources
              ListTile(
                leading: const Icon(Icons.extension_outlined),
                title: Text(t.sourcesTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/settings/sources'),
              ),

              // Fallback sources
              ListTile(
                leading: const Icon(Icons.swap_horiz_outlined),
                title: Text(t.fallbackSourcesTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/settings/fallback-sources'),
              ),

              // Home feed ("Nguồn gợi ý") source selector
              ListTile(
                leading: const Icon(Icons.dynamic_feed_outlined),
                title: Text(t.homeFeedSourceTitle),
                subtitle: Text(
                  homeFeedCapable.isEmpty
                      ? t.homeFeedSourceSubtitle
                      : _homeFeedSourceLabel(
                          t,
                          homeFeedSource,
                          homeFeedCapable,
                        ),
                ),
                enabled: homeFeedCapable.isNotEmpty,
                trailing: homeFeedCapable.isEmpty
                    ? null
                    : const Icon(Icons.chevron_right),
                onTap: homeFeedCapable.isEmpty
                    ? null
                    : () => _showHomeFeedSourceChooser(
                        context,
                        ref,
                        t,
                        homeFeedSource,
                        homeFeedCapable,
                      ),
              ),
            ],
          ),
          _SettingsGroup(
            title: t.settingsGroupDownloads,
            children: [
              // Download folder (tap to change)
              folderAsync.when(
                loading: () => ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(t.settingDownloadFolder),
                  subtitle: const Text('…'),
                ),
                error: (_, _) => ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(t.settingDownloadFolder),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _pickDownloadFolder(context, ref),
                ),
                data: (path) => ListTile(
                  leading: const Icon(Icons.folder_outlined),
                  title: Text(t.settingDownloadFolder),
                  subtitle: Text(
                    path,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.merge(context.tokens.mono),
                  ),
                  trailing: const Icon(Icons.edit_outlined),
                  onTap: () => _pickDownloadFolder(context, ref),
                ),
              ),

              ListTile(
                leading: const Icon(Icons.drive_file_rename_outline),
                title: Text(t.fileSettingsTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const DownloadFileSettingsScreen(),
                  ),
                ),
              ),

              ListTile(
                leading: const Icon(Icons.downloading_outlined),
                title: Text(t.settingSimultaneousDownloads),
                trailing: DropdownButton<int>(
                  value: ref.watch(simultaneousDownloadsProvider),
                  items: [
                    for (final n in [1, 2, 3])
                      DropdownMenuItem(value: n, child: Text('$n')),
                  ],
                  onChanged: (n) {
                    if (n != null) {
                      ref.read(simultaneousDownloadsProvider.notifier).set(n);
                    }
                  },
                ),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.wifi),
                title: Text(t.settingWifiOnly),
                subtitle: Text(t.settingWifiOnlyDescription),
                value: ref.watch(wifiOnlyProvider),
                onChanged: ref.read(wifiOnlyProvider.notifier).set,
              ),

              // Folder layout
              ListTile(
                leading: const Icon(Icons.folder_copy_outlined),
                title: Text(t.settingFolderLayout),
                subtitle: Text(_folderLayoutLabel(t, folderLayout)),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _pickFolderLayout(context, ref, folderLayout),
              ),

              // Ask before download
              SwitchListTile(
                secondary: const Icon(Icons.tune_outlined),
                title: Text(t.settingAskBeforeDownload),
                subtitle: Text(t.settingAskBeforeDownloadDesc),
                value: askBefore,
                onChanged: (v) =>
                    ref.read(askBeforeDownloadProvider.notifier).set(v),
              ),

              // Embed metadata
              SwitchListTile(
                secondary: const Icon(Icons.tag),
                title: Text(t.settingEmbedMetadata),
                subtitle: Text(t.settingEmbedMetadataDesc),
                value: embedMeta,
                onChanged: (v) =>
                    ref.read(embedMetadataProvider.notifier).set(v),
              ),

              // Embed cover art
              SwitchListTile(
                secondary: const Icon(Icons.image_outlined),
                title: Text(t.settingEmbedCover),
                subtitle: Text(t.settingEmbedCoverDesc),
                value: embedCover,
                onChanged: (v) => ref.read(embedCoverProvider.notifier).set(v),
              ),

              ListTile(
                leading: const Icon(Icons.lyrics_outlined),
                title: Text(t.lyricsSettingsTitle),
                subtitle: Text(t.lyricsSettingsDescription),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const LyricsSettingsScreen(),
                  ),
                ),
              ),
            ],
          ),
          _SettingsGroup(
            title: t.settingsGroupQuality,
            children: [
              SwitchListTile(
                secondary: const Icon(Icons.high_quality_outlined),
                title: Text(t.downloadRedownloadFakeHiRes),
                subtitle: Text(t.downloadRedownloadFakeHiResSubtitle),
                value: ref.watch(redownloadFakeHiResProvider),
                onChanged: ref.read(redownloadFakeHiResProvider.notifier).set,
              ),

              ListTile(
                leading: const Icon(Icons.transform),
                title: Text(t.downloadAutoConvert),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const AutoConvertSettingsScreen(),
                  ),
                ),
              ),
            ],
          ),
          _SettingsGroup(
            title: t.settingsGroupApp,
            children: [
              // Check for app updates (GitHub Releases)
              ListTile(
                leading: const Icon(Icons.system_update_outlined),
                title: Text(t.settingCheckUpdate),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _checkForUpdates(context),
              ),

              ListTile(
                leading: const Icon(Icons.article_outlined),
                title: Text(t.logsTitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push('/settings/logs'),
              ),
            ],
          ),
          _SettingsGroup(title: t.aboutTitle, children: const [_AboutCard()]),
        ],
      ),
    );
  }
}

String _folderLayoutLabel(AppLocalizations t, FolderOrganization mode) =>
    switch (mode) {
      FolderOrganization.none => t.folderLayoutNone,
      FolderOrganization.artist => t.folderLayoutArtist,
      FolderOrganization.album => t.folderLayoutAlbum,
      FolderOrganization.artistAlbum => t.folderLayoutArtistAlbum,
      FolderOrganization.playlist => t.folderLayoutPlaylist,
    };

Future<void> _pickFolderLayout(
  BuildContext context,
  WidgetRef ref,
  FolderOrganization current,
) async {
  final t = AppLocalizations.of(context);
  final picked = await showDialog<FolderOrganization>(
    context: context,
    builder: (ctx) => SimpleDialog(
      title: Text(t.settingFolderLayout),
      children: [
        RadioGroup<FolderOrganization>(
          groupValue: current,
          onChanged: (v) => Navigator.of(ctx).pop(v),
          child: Column(
            children: [
              for (final mode in FolderOrganization.values)
                RadioListTile<FolderOrganization>(
                  value: mode,
                  title: Text(_folderLayoutLabel(t, mode)),
                ),
            ],
          ),
        ),
      ],
    ),
  );
  if (picked != null) {
    await ref.read(folderOrganizationProvider.notifier).set(picked);
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.only(top: AppSpace.xl, bottom: AppSpace.sm),
        child: Text(
          title.toUpperCase(),
          style: AppText.caption.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
      Material(
        color: Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadius.md),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) Divider(height: 1, color: context.tokens.lineSoft),
              children[i],
            ],
          ],
        ),
      ),
    ],
  );
}

class _AboutCard extends ConsumerStatefulWidget {
  const _AboutCard();

  @override
  ConsumerState<_AboutCard> createState() => _AboutCardState();
}

class _AboutCardState extends ConsumerState<_AboutCard> {
  String? _version;

  @override
  void initState() {
    super.initState();
    _loadVersion();
  }

  Future<void> _loadVersion() async {
    try {
      final version = await ref.read(readAppVersionProvider)();
      if (mounted) setState(() => _version = version);
    } catch (_) {
      // About remains usable when platform package metadata is unavailable.
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final version = _version;
    final entry = version == null ? null : whatsNewEntryFor(version);
    return Padding(
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  border: Border.all(color: context.tokens.lineSoft),
                ),
                child: const BrandMark(size: 40),
              ),
              const SizedBox(width: AppSpace.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t.appTitle, style: AppText.section),
                    if (_version != null)
                      Text(
                        'v$_version',
                        style: AppText.caption.merge(context.tokens.mono),
                      ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: AppSpace.sm,
            children: [
              if (entry != null)
                TextButton(
                  onPressed: () => showWhatsNew(context, ref, entry),
                  child: Text(t.whatsNewTitle),
                ),
              TextButton(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: t.appTitle,
                  applicationVersion: _version,
                ),
                child: Text(t.aboutLicenses),
              ),
              TextButton(
                onPressed: () async {
                  try {
                    if (await launchUrl(
                      Uri.parse('https://github.com/HDShinobi/flaive'),
                      mode: LaunchMode.externalApplication,
                    )) {
                      return;
                    }
                  } catch (_) {
                    // Launch failures use the same feedback as a false result.
                  }
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(t.linkOpenFailed)));
                },
                child: Text(t.aboutGitHub),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
