import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../models/track.dart';
import '../providers/download_queue_provider.dart';
import '../providers/extensions_provider.dart';
import '../providers/online_import_provider.dart';
import '../theme/app_tokens.dart';
import '../utils/import_link.dart';
import '../widgets/download_sheet.dart';
import '../widgets/track_tile.dart';

/// Lists the songs behind a Google Drive, transfer.it, Archive.org link or a
/// Downcode code, to play or download one by one.
class OnlineImportScreen extends ConsumerStatefulWidget {
  const OnlineImportScreen({super.key, this.initialInput});

  /// A link or code to open right away, e.g. one shared from another app.
  final String? initialInput;

  @override
  ConsumerState<OnlineImportScreen> createState() => _OnlineImportScreenState();
}

class _OnlineImportScreenState extends ConsumerState<OnlineImportScreen> {
  late final _input = TextEditingController(text: widget.initialInput);
  final _selected = <String>{};

  @override
  void initState() {
    super.initState();
    if (widget.initialInput?.trim().isNotEmpty ?? false) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _open();
      });
    }
  }

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _open() {
    FocusScope.of(context).unfocus();
    setState(_selected.clear);
    unawaited(ref.read(onlineImportProvider.notifier).resolve(_input.text));
  }

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
    if (!mounted || text == null || text.isEmpty) return;
    _input.text = text;
    _open();
  }

  void _toggle(String id) => setState(() {
    if (!_selected.remove(id)) _selected.add(id);
  });

  Future<void> _download(List<Track> tracks) async {
    if (tracks.isEmpty) return;
    final queue = ref.read(downloadQueueProvider.notifier);
    String? service;
    String? quality;
    if (tracks.first.importSource == null) {
      // Archive.org offers several qualities per song.
      final sources = (ref.read(extensionsProvider).value ?? const [])
          .where((e) => e.enabled && e.hasDownloadProvider)
          .toList();
      final choice = await showDownloadSheet(
        context,
        track: tracks.first,
        batch: tracks,
        sources: sources,
      );
      if (choice == null || !mounted) return;
      service = choice.sourceId;
      quality = choice.quality;
    }
    final result = await queue.enqueueBatch(
      tracks,
      service: service,
      quality: quality,
      // The link names exact files; a similar song already here is not one.
      bypassDuplicateCheck: tracks.first.importSource != null,
    );
    if (!mounted) return;
    setState(_selected.clear);
    showBatchDownloadResult(context, result);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final state = ref.watch(onlineImportProvider);
    final result = state.value;
    final chosen = result?.tracks.where((e) => _selected.contains(e.id)).toList();
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(28),
      borderSide: BorderSide(color: Theme.of(context).colorScheme.outline),
    );

    return Scaffold(
      appBar: _selected.isEmpty || result == null
          ? AppBar(title: Text(t.importTitle))
          : AppBar(
              leading: IconButton(
                key: const Key('selectionClear'),
                icon: const Icon(Icons.close),
                tooltip: t.selectionClear,
                onPressed: () => setState(_selected.clear),
              ),
              title: Text(t.selectionCount(_selected.length)),
              actions: [
                IconButton(
                  icon: const Icon(Icons.select_all),
                  tooltip: t.importSelectAll,
                  onPressed: () => setState(
                    () => _selected.addAll(result.tracks.map((e) => e.id)),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.download_outlined),
                  tooltip: t.downloadCta,
                  onPressed: () => unawaited(_download(chosen!)),
                ),
              ],
            ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: TextField(
              controller: _input,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.go,
              autocorrect: false,
              decoration: InputDecoration(
                hintText: t.importHint,
                prefixIcon: const Icon(Icons.link),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.content_paste_go),
                  tooltip: t.importPaste,
                  onPressed: () => unawaited(_paste()),
                ),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surfaceContainerLow,
                border: fieldBorder,
                enabledBorder: fieldBorder,
              ),
              onSubmitted: (_) => _open(),
            ),
          ),
          Expanded(
            child: state.when(
              loading: () => Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: AppSpace.md),
                    Text(t.importLoading),
                  ],
                ),
              ),
              error: (error, _) => _Message(
                icon: Icons.link_off,
                text:
                    importErrorText(t, onlineImportErrorCode(error)) ??
                    t.importErrorGeneric,
              ),
              data: (result) => result == null
                  ? _Message(icon: Icons.cloud_download_outlined, text: t.importHelp)
                  : _songs(t, result),
            ),
          ),
        ],
      ),
    );
  }

  Widget _songs(AppLocalizations t, OnlineImport result) {
    ref.watch(downloadQueueProvider); // rebuild rows when the queue changes
    final queue = ref.read(downloadQueueProvider.notifier);
    return ListView.builder(
      itemCount: result.tracks.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return _Header(
            result: result,
            onDownloadAll: () => unawaited(_download(result.tracks)),
          );
        }
        final track = result.tracks[index - 1];
        return TrackTile(
          track: track,
          qualityHint: _quality(track),
          selectionMode: _selected.isNotEmpty,
          selected: _selected.contains(track.id),
          onDownload: () => unawaited(_download([track])),
          onLongPress: () => _toggle(track.id),
          onSelectToggle: () => _toggle(track.id),
          downloadState: queue.stateForTrack(track.id),
        );
      },
    );
  }

  /// Format and size. Drive folders do not tell the size of their files.
  String? _quality(Track track) {
    final file = track.importSource?['file'];
    final zip = file is Map ? file['zip'] : null;
    final size = (zip is Map ? zip['size'] : file is Map ? file['size'] : null) as num?;
    return [
      ?track.qualityBadge,
      if (size != null && size > 0) '${(size / 1048576).toStringAsFixed(1)} MB',
    ].join(' · ').nullIfEmpty;
  }
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

class _Header extends StatelessWidget {
  const _Header({required this.result, required this.onDownloadAll});

  final OnlineImport result;
  final VoidCallback onDownloadAll;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final cover = result.coverUrl;
    final placeholder = ColoredBox(
      color: context.tokens.surface3,
      child: Icon(Icons.album_outlined, color: cs.onSurfaceVariant),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: SizedBox.square(
                  dimension: 72,
                  // Not cached on disk: the address changes with every run.
                  child: cover == null || cover.isEmpty
                      ? placeholder
                      : Image.network(
                          cover,
                          fit: BoxFit.cover,
                          cacheWidth: 216,
                          errorBuilder: (_, _, _) => placeholder,
                        ),
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      result.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.section,
                    ),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      t.importSongCount(result.tracks.length),
                      style: AppText.caption.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (result.skipped > 0) ...[
            const SizedBox(height: AppSpace.sm),
            Text(
              t.importSkipped(result.skipped),
              style: AppText.caption.copyWith(color: cs.error),
            ),
          ],
          const SizedBox(height: AppSpace.md),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onDownloadAll,
              icon: const Icon(Icons.download_outlined),
              label: Text(t.importDownloadAll),
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpace.page,
          AppSpace.page,
          AppSpace.page,
          AppSpace.page + context.bottomInset,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 40, color: cs.onSurfaceVariant),
            const SizedBox(height: AppSpace.md),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(color: cs.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}
