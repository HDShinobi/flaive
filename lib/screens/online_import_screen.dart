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
  final _collapsed = <String>{};
  bool _queueing = false;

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
    setState(() {
      _selected.clear();
      _collapsed.clear();
    });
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

  Future<void> _downloadAlbums(List<ImportAlbum> albums) async {
    if (albums.length == 1 && albums.first.tracks != null) {
      return _download(albums.first.tracks!);
    }
    setState(() => _queueing = true);
    try {
      final result = await ref.read(onlineImportProvider.notifier).download(albums);
      if (!mounted) return;
      if (result.failed > 0) {
        final t = AppLocalizations.of(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(t.importAlbumsFailed(result.failed))),
        );
      } else {
        showBatchDownloadResult(context, (
          added: result.added,
          downloaded: result.downloaded,
          queued: result.queued,
        ));
      }
    } finally {
      if (mounted) setState(() => _queueing = false);
    }
  }

  Future<void> _askPassword([String? albumId]) async {
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(shared: albumId != null),
    );
    if (password == null || !mounted) return;
    await ref.read(onlineImportProvider.notifier).unlock(albumId, password);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final state = ref.watch(onlineImportProvider);
    final result = state.value;
    final chosen = result?.allTracks.where((e) => _selected.contains(e.id)).toList();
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
                    () => _selected.addAll(result.allTracks.map((e) => e.id)),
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
                icon: importNeedsPassword(error)
                    ? Icons.lock_outline
                    : Icons.link_off,
                action: importNeedsPassword(error)
                    ? FilledButton(
                        onPressed: () => unawaited(_askPassword()),
                        child: Text(t.importEnterPassword),
                      )
                    : null,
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
    final albums = result.albums;
    // A single album is already named at the top.
    final sections = albums.length > 1;
    final rows = <(ImportAlbum, Track?)>[
      for (final album in albums) ...[
        if (sections) (album, null),
        if (!_collapsed.contains(album.id))
          for (final track in album.tracks ?? const <Track>[]) (album, track),
      ],
    ];
    return ListView.builder(
      padding: EdgeInsets.only(bottom: context.bottomInset),
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return _Header(
            result: result,
            albumCount: albums.length,
            onDownloadAll: _queueing
                ? null
                : () => unawaited(_downloadAlbums(albums)),
          );
        }
        final (album, track) = rows[index - 1];
        if (track == null) {
          return _AlbumHeader(
            key: ValueKey(album.id),
            album: album,
            collapsed: _collapsed.contains(album.id),
            onToggle: () => setState(() {
              if (!_collapsed.remove(album.id)) _collapsed.add(album.id);
            }),
            onDownload: _queueing
                ? null
                : () => unawaited(_downloadAlbums([album])),
            onUnlock: () => unawaited(_askPassword(album.id)),
          );
        }
        return TrackTile(
          track: track,
          showAlbum: false,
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
  const _Header({
    required this.result,
    required this.albumCount,
    required this.onDownloadAll,
  });

  final OnlineImport result;
  final int albumCount;
  final VoidCallback? onDownloadAll;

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
                      [
                        if (albumCount > 1) t.importAlbumCount(albumCount),
                        // Unknown until every archive was read.
                        if (result.archives.every((e) => e.tracks != null))
                          t.importSongCount(result.allTracks.length),
                      ].join(' · '),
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

/// Names one album. An archive on screen asks for its songs by itself.
class _AlbumHeader extends ConsumerStatefulWidget {
  const _AlbumHeader({
    super.key,
    required this.album,
    required this.collapsed,
    required this.onToggle,
    required this.onDownload,
    required this.onUnlock,
  });

  final ImportAlbum album;
  final bool collapsed;
  final VoidCallback onToggle;
  final VoidCallback? onDownload;
  final VoidCallback onUnlock;

  @override
  ConsumerState<_AlbumHeader> createState() => _AlbumHeaderState();
}

class _AlbumHeaderState extends ConsumerState<_AlbumHeader> {
  late final OnlineImportNotifier _import;

  @override
  void initState() {
    super.initState();
    _import = ref.read(onlineImportProvider.notifier);
    if (widget.album.tracks == null && widget.album.error == null) {
      unawaited(_import.want(widget.album.id));
    }
  }

  @override
  void dispose() {
    _import.unwant(widget.album.id);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final album = widget.album;
    final error = album.error;
    final locked = album.isLocked;
    // A lock is no failure until a password was refused.
    final failed = error != null && onlineImportErrorCode(error) != 'locked';
    final status = error != null
        ? importErrorText(t, onlineImportErrorCode(error)) ?? t.importErrorGeneric
        : switch (album.tracks) {
            null => t.importAlbumReading,
            final tracks => [
              t.importSongCount(tracks.length),
              if (album.skipped > 0) t.importSkipped(album.skipped),
            ].join(' · '),
          };
    return InkWell(
      onTap: album.tracks == null ? null : widget.onToggle,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 8, 8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.section,
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(
                    status,
                    style: AppText.caption.copyWith(
                      color: failed ? cs.error : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            if (album.tracks != null)
              Icon(
                widget.collapsed ? Icons.expand_more : Icons.expand_less,
                color: cs.onSurfaceVariant,
              ),
            if (locked)
              TextButton.icon(
                onPressed: widget.onUnlock,
                icon: const Icon(Icons.lock_outline),
                label: Text(t.importEnterPassword),
              )
            else if (failed)
              IconButton(
                icon: const Icon(Icons.refresh),
                tooltip: t.importAlbumRetry,
                onPressed: () => unawaited(_import.retry(album.id)),
              )
            else
              TextButton.icon(
                onPressed: widget.onDownload,
                icon: const Icon(Icons.download_outlined),
                label: Text(t.importDownloadAlbum),
              ),
          ],
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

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
            if (action != null) ...[
              const SizedBox(height: AppSpace.md),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Returns the password, or null when cancelled.
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.shared});

  /// Whether other albums may open with the same password.
  final bool shared;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (_password.text.isNotEmpty) Navigator.pop(context, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(t.importEnterPassword),
      // Shown as typed: it is mostly copied from the post that shares the link.
      content: TextField(
        controller: _password,
        autofocus: true,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(
          hintText: t.importPasswordHint,
          helperText: widget.shared ? t.importPasswordNote : null,
          helperMaxLines: 2,
        ),
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(MaterialLocalizations.of(context).cancelButtonLabel),
        ),
        FilledButton(onPressed: _submit, child: Text(t.importUnlock)),
      ],
    );
  }
}
