import 'dart:math' as math;
import 'dart:async';

import '../providers/batch_re_enrich_provider.dart';
import '../providers/library_busy_provider.dart';
import '../providers/download_options_provider.dart';
import '../widgets/batch_re_enrich_panel.dart';
import '../theme/app_tokens.dart';

import 'download_history_screen.dart';
import 'library_reorganize_screen.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/providers/library_provider.dart';
import 'package:lossless_music_download/screens/library_album_screen.dart';
import 'package:lossless_music_download/widgets/cover_art.dart';
import 'package:lossless_music_download/widgets/library_track_tile.dart';
import 'package:lossless_music_download/widgets/serve_banner.dart';

class LibraryScreen extends ConsumerStatefulWidget {
  const LibraryScreen({super.key});

  @override
  ConsumerState<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends ConsumerState<LibraryScreen> {
  final _selected = <String>{};
  bool get _selecting => _selected.isNotEmpty;

  void _toggle(LibraryEntry entry) => setState(() {
    if (!_selected.add(entry.path)) _selected.remove(entry.path);
  });

  int _segment = 0; // 0=All, 1=Albums, 2=Singles
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() {
      setState(() => _searchQuery = _searchCtrl.text.toLowerCase().trim());
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<LibraryEntry> _filter(List<LibraryEntry> all) {
    if (_searchQuery.isEmpty) return all;
    return all.where((e) {
      final title = (e.title ?? e.name).toLowerCase();
      final artist = e.artistName?.toLowerCase() ?? '';
      return title.contains(_searchQuery) || artist.contains(_searchQuery);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final asyncEntries = ref.watch(sortedLibraryProvider);
    final failures = ref.watch(libraryStateProvider).scanFailures;
    final sort = ref.watch(librarySortProvider);
    final libraryBusy = ref.watch(libraryBusyProvider);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: math.max(
          kToolbarHeight,
          MediaQuery.textScalerOf(context).scale(34) * 1.25 + 8,
        ),
        leading: _selecting
            ? IconButton(
                icon: const Icon(Icons.close),
                tooltip: t.batchRefreshDismiss,
                onPressed: () => setState(_selected.clear),
              )
            : null,
        // Four actions leave little room on a small phone with large text.
        title: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            _selecting ? t.librarySelectedCount(_selected.length) : t.tabLibrary,
            style: AppText.pageTitle,
          ),
        ),
        actions: [
          PopupMenuButton<LibrarySort>(
            icon: const Icon(Icons.sort),
            tooltip: t.librarySort,
            initialValue: sort,
            onSelected: (value) => ref
                .read(librarySortPreferenceProvider.notifier)
                .set(value.name),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: LibrarySort.title,
                child: Text(t.librarySortTitle),
              ),
              PopupMenuItem(
                value: LibrarySort.sizeDesc,
                child: Text(t.librarySortSizeDesc),
              ),
              PopupMenuItem(
                value: LibrarySort.sizeAsc,
                child: Text(t.librarySortSizeAsc),
              ),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.drive_file_move_outlined),
            tooltip: t.reorganizeExisting,
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => LibraryReorganizeScreen(
                    selection: _selecting ? Set.of(_selected) : null,
                  ),
                ),
              );
              if (mounted) setState(_selected.clear);
            },
          ),
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: t.downloadHistory,
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const DownloadHistoryScreen(),
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: t.refresh,
            onPressed: () => ref.invalidate(libraryProvider),
          ),
        ],
      ),
      extendBody: true,
      bottomNavigationBar: const BatchReEnrichPanel(),
      body: asyncEntries.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(t.libraryError)),
        data: (entries) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Below the bar, where the actions cannot squeeze it.
              if (!_selecting)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    _countLine(t, entries),
                    style: context.tokens.mono
                        .merge(AppText.caption)
                        .copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                ),
              if (failures.isNotEmpty)
                ListTile(
                  leading: const Icon(Icons.warning_amber_outlined),
                  title: Text(t.libraryScanFailureCount(failures.length)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showModalBottomSheet<void>(
                    context: context,
                    useRootNavigator: true,
                    isScrollControlled: true,
                    builder: (context) => SafeArea(
                      child: SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.6,
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(16),
                              child: Text(
                                t.libraryScanFailureCount(failures.length),
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ),
                            Expanded(
                              child: ListView.builder(
                                itemCount: failures.length,
                                itemBuilder: (_, index) => ListTile(
                                  title: Text(failures[index].fileName),
                                  subtitle: Text(failures[index].message),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (entries.isEmpty)
                Expanded(child: Center(child: Text(t.libraryEmpty)))
              else ...[
                if (_selecting)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Wrap(
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: () => setState(() {
                            _selected.addAll(
                              _filter(entries)
                                  .where(
                                    (e) => _segment != 2 || e.albumName == null,
                                  )
                                  .map((e) => e.path),
                            );
                          }),
                          child: Text(t.librarySelectAll),
                        ),
                        TextButton(
                          onPressed: () => setState(() {
                            final albums = entries
                                .where(
                                  (e) =>
                                      _selected.contains(e.path) &&
                                      e.albumName != null,
                                )
                                .map(
                                  (e) => (
                                    (e.artistName ?? '').toLowerCase(),
                                    e.albumName!.toLowerCase(),
                                  ),
                                )
                                .toSet();
                            _selected.addAll(
                              entries
                                  .where(
                                    (e) =>
                                        e.albumName != null &&
                                        albums.contains((
                                          (e.artistName ?? '').toLowerCase(),
                                          e.albumName!.toLowerCase(),
                                        )),
                                  )
                                  .map((e) => e.path),
                            );
                          }),
                          child: Text(t.librarySelectAlbum),
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.auto_fix_high),
                          onPressed: libraryBusy
                              ? null
                              : () {
                                  final tracks = entries
                                      .where((e) => _selected.contains(e.path))
                                      .toList();
                                  unawaited(
                                    ref
                                        .read(batchReEnrichProvider.notifier)
                                        .start(tracks),
                                  );
                                  setState(_selected.clear);
                                },
                          label: Text(t.batchRefreshMetadata),
                        ),
                        if (libraryBusy) Text(t.libraryBusyHint),
                      ],
                    ),
                  ),
                Expanded(child: _buildContent(entries)),
              ],
            ],
          );
        },
      ),
    );
  }

  String _countLine(AppLocalizations t, List<LibraryEntry> entries) {
    final bytes = entries.fold<int>(0, (sum, entry) => sum + entry.sizeBytes);
    if (bytes == 0) return t.libraryCount(entries.length);
    final gb = bytes / (1024 * 1024 * 1024);
    final number = NumberFormat.decimalPatternDigits(
      locale: t.localeName,
      decimalDigits: gb >= 1 ? 1 : 0,
    );
    return t.libraryCountSize(
      entries.length,
      gb >= 1
          ? '${number.format(gb)} GB'
          : '${number.format((bytes / (1024 * 1024)).ceil())} MB',
    );
  }

  Widget _buildContent(List<LibraryEntry> entries) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final filtered = _filter(entries);
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(28),
      borderSide: BorderSide(color: scheme.outline),
    );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: t.librarySearchHint,
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).deleteButtonTooltip,
                        onPressed: _searchCtrl.clear,
                      )
                    : null,
                filled: true,
                fillColor: scheme.surfaceContainerLow,
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: BorderSide(color: scheme.onSurfaceVariant),
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 8,
              children: [
                for (final (index, label) in [
                  t.libraryAll,
                  t.libraryAlbums,
                  t.librarySingles,
                ].indexed)
                  ChoiceChip(
                    label: Text(label),
                    selected: _segment == index,
                    onSelected: (_) => setState(() => _segment = index),
                  ),
              ],
            ),
          ),
        ),
        if (filtered.isEmpty && _searchQuery.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.all(32),
            sliver: SliverToBoxAdapter(
              child: Text(t.libraryNoResults, textAlign: TextAlign.center),
            ),
          )
        else
          switch (_segment) {
            1 => _buildAlbums(filtered),
            2 => _buildTracks(
              filtered.where((e) => e.albumName == null).toList(),
            ),
            _ => _buildTracks(filtered),
          },
        SliverToBoxAdapter(
          child: Theme(
            data: Theme.of(context).copyWith(
              extensions: [
                context.tokens.copyWith(
                  accentSoft: scheme.surfaceContainer,
                  accentLine: context.tokens.lineSoft,
                ),
              ],
            ),
            child: ServeBanner(count: entries.length),
          ),
        ),
        // A builder, because the inset is only known below the scaffold.
        SliverToBoxAdapter(
          child: Builder(
            builder: (context) => SizedBox(height: context.bottomInset),
          ),
        ),
      ],
    );
  }

  Widget _buildTracks(List<LibraryEntry> entries) => SliverList.builder(
    itemCount: entries.length,
    itemBuilder: (context, index) => _trackTile(context, entries[index]),
  );

  Widget _trackTile(BuildContext context, LibraryEntry entry) =>
      LibraryTrackTile(
        entry: entry,
        selected: _selecting ? _selected.contains(entry.path) : null,
        onSelected: (_) => _toggle(entry),
        onLongPress: () => _toggle(entry),
        onTap: () => _selecting
            ? _toggle(entry)
            : context.push('/library/verified', extra: entry),
      );

  Widget _buildAlbums(List<LibraryEntry> entries) {
    // Group entries that have an albumName by (artistName, albumName)
    final grouped = <(String, String), List<LibraryEntry>>{};
    for (final entry in entries) {
      if (entry.albumName == null) continue;
      final key = (entry.artistName ?? '', entry.albumName!);
      grouped.putIfAbsent(key, () => []).add(entry);
    }

    final sort = ref.watch(librarySortProvider);
    final sizes = sort == LibrarySort.title
        ? <(String, String), int>{}
        : {
            for (final album in grouped.entries)
              album.key: album.value.fold<int>(
                0,
                (sum, e) => sum + e.sizeBytes,
              ),
          };
    final albums = grouped.entries.toList();
    if (sort != LibrarySort.title) {
      albums.sort((a, b) {
        final bySize = sizes[a.key]!.compareTo(sizes[b.key]!);
        if (bySize != 0) {
          return sort == LibrarySort.sizeDesc ? -bySize : bySize;
        }
        final byTitle = a.key.$2.compareTo(b.key.$2);
        return byTitle != 0 ? byTitle : a.key.$1.compareTo(b.key.$1);
      });
    }

    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverGrid.builder(
        // Two columns on a phone, more on a tablet or on its side.
        gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: 240,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
        ),
        itemCount: albums.length,
        itemBuilder: (context, index) {
          final (artist, album) = albums[index].key;
          final tracks = albums[index].value;
          final heroTag = 'library-$artist-$album';
          return _AlbumTile(
            artist: artist,
            album: album,
            // The first track that has a local cover extracted.
            coverPath: tracks.map((e) => e.coverPath).nonNulls.firstOrNull,
            heroTag: heroTag,
            onLongPress: () => setState(() {
              _selected.addAll(tracks.map((e) => e.path));
              _segment = 0;
            }),
            onTap: () => context.push(
              '/library/album',
              extra: LibraryAlbumRouteArgs(
                artistName: artist,
                albumName: album,
                heroTag: heroTag,
              ),
            ),
          );
        },
      ),
    );
  }
}

/// An album as its cover, with the name over a dark fade. The fade starts above
/// the text and follows its height, so the name is readable on a white cover.
class _AlbumTile extends StatelessWidget {
  const _AlbumTile({
    required this.artist,
    required this.album,
    required this.coverPath,
    required this.heroTag,
    required this.onTap,
    required this.onLongPress,
  });

  final String artist;
  final String album;
  final String? coverPath;
  final Object heroTag;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Hero(
            tag: heroTag,
            child: CoverArt(path: coverPath, decodeWidth: 240),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(14, 52, 14, 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.45, 1],
                  colors: [
                    for (final alpha in const [0.0, 0.76, 0.92])
                      scheme.surface.withValues(alpha: alpha),
                  ],
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    album,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.tileTitle.copyWith(color: scheme.onSurface),
                  ),
                  if (artist.isNotEmpty)
                    Text(
                      artist,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.body.copyWith(color: scheme.onSurface),
                    ),
                ],
              ),
            ),
          ),
          Material(
            type: MaterialType.transparency,
            child: InkWell(onTap: onTap, onLongPress: onLongPress),
          ),
        ],
      ),
    );
  }
}
