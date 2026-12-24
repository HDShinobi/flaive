import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import '../utils/import_link.dart';
import '../utils/service_track_link.dart';
import '../models/search_entities.dart';
import '../models/track.dart';
import '../providers/download_history_provider.dart';
import '../providers/download_options_provider.dart';
import '../providers/download_queue_provider.dart';
import '../providers/extensions_provider.dart';
import '../providers/home_feed_provider.dart';
import '../providers/search_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/brand_mark.dart';
import '../widgets/cover_art.dart';
import '../widgets/cover_page.dart';
import '../widgets/download_sheet.dart';
import '../widgets/track_tile.dart';
import 'album_screen.dart';
import 'artist_screen.dart';
import 'home_feed_view.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  bool _selectionMode = false;
  final Set<String> _selectedIds = {};
  SearchFilter _filter = SearchFilter.all;
  final _searchController = TextEditingController();
  bool _queryEmpty = true;

  /// How far the feed has scrolled; the header turns solid as its cover leaves.
  final _feedOffset = ValueNotifier<double>(0);

  @override
  void dispose() {
    _feedOffset.dispose();
    _searchController.dispose();
    super.dispose();
  }

  // -------------------------------------------------------------------------
  // Selection helpers
  // -------------------------------------------------------------------------

  void _submit(String input) {
    final search = ref.read(searchProvider.notifier);
    final link = firstWebLink(input);
    if (isImportInput(input)) {
      unawaited(context.push('/search/import', extra: input.trim()));
    } else if (link != null) {
      unawaited(search.resolveFromUrl(link));
    } else {
      unawaited(search.search(input));
    }
  }

  void _enterSelectionMode(String trackId) {
    setState(() {
      _selectionMode = true;
      _selectedIds.add(trackId);
    });
  }

  void _toggleSelection(String trackId) {
    setState(() {
      if (_selectedIds.contains(trackId)) {
        _selectedIds.remove(trackId);
      } else {
        _selectedIds.add(trackId);
      }
    });
  }

  void _exitSelectionMode() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  // -------------------------------------------------------------------------
  // Single-track download (normal mode)
  // -------------------------------------------------------------------------

  Future<void> _onDownload(BuildContext context, Track track) async {
    final askBefore = ref.read(askBeforeDownloadProvider);
    if (askBefore) {
      await _showPickerSheet(context, track);
      return;
    }
    // Quick enqueue: first enabled download source, hires quality.
    final queue = ref.read(downloadQueueProvider.notifier);
    final sources = downloadSourcesFor([track],
        ref
            .read(extensionsProvider)
            .value
            ?.where((e) => e.enabled && e.hasDownloadProvider)
            .toList() ??
        []);
    await showDownloadAdmission(context, queue.enqueue(
      track,
      service: sources.isNotEmpty ? sources.first.id : null,
      quality: 'hires',
    ));
  }

  Future<void> _showPickerSheet(BuildContext context, Track track) async {
    final queue = ref.read(downloadQueueProvider.notifier);
    final sources =
        ref
            .read(extensionsProvider)
            .value
            ?.where((e) => e.enabled && e.hasDownloadProvider)
            .toList() ??
        [];
    if (!context.mounted) return;

    final choice = await showDownloadSheet(
      context,
      track: track,
      sources: sources,
    );
    if (!context.mounted) return;
    if (choice == null) return; // cancelled

    await showDownloadAdmission(context,
      queue.enqueue(track, service: choice.sourceId, quality: choice.quality));
  }

  // -------------------------------------------------------------------------
  // Batch download (selection mode)
  // -------------------------------------------------------------------------

  Future<void> _batchDownload(List<Track> allTracks) async {
    final selected = allTracks
        .where((tr) => _selectedIds.contains(tr.id))
        .toList();
    if (selected.isEmpty) return;

    final sources =
        ref
            .read(extensionsProvider)
            .value
            ?.where((e) => e.enabled && e.hasDownloadProvider)
            .toList() ??
        [];
    if (!mounted) return;

    final choice = await showDownloadSheet(
      context,
      track: selected.first,
      batch: selected,
      sources: sources,
    );
    if (!mounted) return;
    if (choice == null) return; // user cancelled — nothing enqueued

    final queue = ref.read(downloadQueueProvider.notifier);
    final result = await queue.enqueueBatch(selected,
      service: choice.sourceId, quality: choice.quality);
    if (!mounted) return;
    showBatchDownloadResult(context, result);
    _exitSelectionMode();
  }

  Widget _buildFilterBar(AppLocalizations t) {
    final items = <(SearchFilter, String)>[
      (SearchFilter.all, t.filterAll),
      (SearchFilter.song, t.filterSong),
      (SearchFilter.artist, t.filterArtist),
      (SearchFilter.album, t.filterAlbum),
    ];
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          for (final (f, label) in items)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: FilterChip(
                label: Text(label),
                selected: _filter == f,
                onSelected: (_) => setState(() => _filter = f),
              ),
            ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------------------
  // Build
  // -------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final asyncExts = ref.watch(extensionsProvider);
    final enabledCount = asyncExts.when(
      data: (exts) => exts.where((e) => e.enabled).length,
      loading: () => 0,
      error: (e, st) => 0,
    );

    final AppBar appBar;
    if (_selectionMode && _selectedIds.isNotEmpty) {
      appBar = AppBar(
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: false,
        title: Text(t.selectionCount(_selectedIds.length)),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: t.downloadCta,
            onPressed: () {
              final tracks = ref.read(searchProvider).value?.tracks ?? [];
              unawaited(_batchDownload(tracks));
            },
          ),
          IconButton(
            key: const Key('selectionClear'),
            icon: const Icon(Icons.close),
            tooltip: t.selectionClear,
            onPressed: _exitSelectionMode,
          ),
        ],
      );
    } else {
      appBar = AppBar(
        backgroundColor: Colors.transparent,
        title: Row(
          children: [
            const BrandMark(size: 28),
            const SizedBox(width: AppSpace.sm),
            Flexible(
              child: Text.rich(
                accentSafeSpan(t.tabSearch, AppText.pageTitle),
                style: AppText.pageTitle,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: AppSpace.page),
            child: SizedBox(
              height: 36,
              child: TextButton(
                key: const Key('sourceBanner'),
                style: TextButton.styleFrom(
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainer,
                  foregroundColor: Theme.of(
                    context,
                  ).colorScheme.onSurfaceVariant,
                  side: BorderSide(
                    color: Theme.of(context).colorScheme.outline,
                  ),
                  shape: const StadiumBorder(),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                ),
                onPressed: () => context.push('/settings/sources'),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.extension_outlined,
                      size: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Text(
                      '$enabledCount',
                      style: AppText.caption.merge(context.tokens.mono),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    Text(t.sourcesCompact, style: AppText.caption),
                  ],
                ),
              ),
            ),
          ),
        ],
        // If we somehow ended up in selection mode with 0 selected, show close
        leading: _selectionMode
            ? IconButton(
                key: const Key('selectionClear'),
                icon: const Icon(Icons.close),
                onPressed: _exitSelectionMode,
              )
            : null,
      );
    }

    final hasCover =
        _queryEmpty &&
        leadFeedItem(ref.watch(homeFeedControllerProvider).value ?? const []) !=
            null;
    final scheme = Theme.of(context).colorScheme;
    final fieldBorder = OutlineInputBorder(
      borderRadius: BorderRadius.circular(28),
      borderSide: BorderSide(color: scheme.outline),
    );

    final header = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        appBar,
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: TextField(
            controller: _searchController,
            decoration: InputDecoration(
              hintText: t.searchHint,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: IconButton(
                key: const Key('openImport'),
                icon: const Icon(Icons.add_link),
                tooltip: t.importTitle,
                onPressed: () => unawaited(context.push('/search/import')),
              ),
              filled: true,
              fillColor: scheme.surfaceContainerLow.withValues(alpha: 0.88),
              border: fieldBorder,
              enabledBorder: fieldBorder,
              focusedBorder: fieldBorder.copyWith(
                borderSide: BorderSide(color: scheme.onSurfaceVariant),
              ),
            ),
            onSubmitted: _submit,
            onChanged: (v) {
              final empty = v.trim().isEmpty;
              if (empty != _queryEmpty) _feedOffset.value = 0;
              setState(() => _queryEmpty = empty);
            },
          ),
        ),
        // The feed has nothing to filter; selection mode only acts on songs.
        if (!_selectionMode && !_queryEmpty) _buildFilterBar(t),
      ],
    );

    return Scaffold(
      // The body gets the header's real height as top padding, so the feed can
      // run its cover behind it.
      extendBodyBehindAppBar: true,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(320),
        child: ValueListenableBuilder(
          valueListenable: _feedOffset,
          builder: (context, offset, child) => Material(
            color: scheme.surface.withValues(
              alpha: hasCover ? (offset / 90).clamp(0.0, 1.0) : 1,
            ),
            child: child,
          ),
          child: header,
        ),
      ),
      body: NotificationListener<ScrollUpdateNotification>(
        onNotification: (notification) {
          if (notification.metrics.axis == Axis.vertical) {
            _feedOffset.value = notification.metrics.pixels;
          }
          return false;
        },
        child: _SearchBody(
          filter: _filter,
          selectionMode: _selectionMode,
          selectedIds: _selectedIds,
          isQueryEmpty: _queryEmpty,
          onDownload: (ctx, track) => unawaited(_onDownload(ctx, track)),
          onLongPress: (trackId) => _enterSelectionMode(trackId),
          onSelectToggle: (trackId) => _toggleSelection(trackId),
        ),
      ),
    );
  }
}

class _SearchBody extends ConsumerWidget {
  final SearchFilter filter;
  final bool selectionMode;
  final Set<String> selectedIds;
  final bool isQueryEmpty;
  final void Function(BuildContext context, Track track) onDownload;
  final void Function(String trackId) onLongPress;
  final void Function(String trackId) onSelectToggle;

  const _SearchBody({
    required this.filter,
    required this.selectionMode,
    required this.selectedIds,
    required this.isQueryEmpty,
    required this.onDownload,
    required this.onLongPress,
    required this.onSelectToggle,
  });

  Widget _existingEmptyState(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final enabled = ref
        .watch(extensionsProvider)
        .maybeWhen(
          data: (x) => x.where((e) => e.enabled).length,
          orElse: () => 0,
        );
    return Center(
      child: Padding(
        padding: MediaQuery.paddingOf(context) + const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              enabled == 0 ? Icons.extension_outlined : Icons.search,
              size: 48,
              color: context.tokens.muted2,
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              enabled == 0 ? t.searchNoSources : t.searchEmpty,
              textAlign: TextAlign.center,
              style: AppText.title.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(downloadQueueProvider); // rebuild tiles when queue changes
    final t = AppLocalizations.of(context);

    if (isQueryEmpty) {
      final feed = ref.watch(homeFeedControllerProvider);
      return feed.when(
        data: (sections) => sections.isEmpty
            ? _existingEmptyState(context, ref)
            : HomeFeedView(sections: sections, onDownload: onDownload),
        loading: () => const HomeFeedSkeleton(),
        error: (_, _) => _existingEmptyState(context, ref),
      );
    }

    return ref
        .watch(searchProvider)
        .when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, st) => Center(child: Text(t.searchError)),
          data: (results) {
            if (results.isEmpty) {
              return _existingEmptyState(context, ref);
            }

            // In selection mode only tracks are actionable; otherwise honour the
            // filter. "All" shows section headers; a single filter is a flat list.
            final showArtists =
                !selectionMode &&
                (filter == SearchFilter.all || filter == SearchFilter.artist) &&
                results.artists.isNotEmpty;
            final showAlbums =
                !selectionMode &&
                (filter == SearchFilter.all || filter == SearchFilter.album) &&
                results.albums.isNotEmpty;
            final showSongs =
                (selectionMode ||
                    filter == SearchFilter.all ||
                    filter == SearchFilter.song) &&
                results.tracks.isNotEmpty;
            final downloaded =
                ref
                    .watch(
                      downloadedTracksProvider(
                        HistoryLookupBatch(results.tracks),
                      ),
                    )
                    .value ??
                const <String>{};
            final withHeaders = !selectionMode && filter == SearchFilter.all;

            // Section order: Songs → Albums → Artists.
            final children = <Widget>[];
            if (showSongs) {
              if (withHeaders) {
                children.add(SectionHeading(t.filterSong));
              }
              for (final track in results.tracks) {
                children.add(
                  TrackTile(
                    track: track,
                    onCopyLink: () => copyServiceTrackLink(context, track),
                    downloaded: downloaded.contains(historyLookupKey(track)),
                    qualityHint: track.qualityBadge,
                    selectionMode: selectionMode,
                    selected: selectedIds.contains(track.id),
                    onDownload: () => onDownload(context, track),
                    onLongPress: () => onLongPress(track.id),
                    onSelectToggle: () => onSelectToggle(track.id),
                    // No artist/album links on track rows — the Albums/Artists
                    // sections below are the place to open those pages.
                    downloadState: ref
                        .read(downloadQueueProvider.notifier)
                        .stateForTrack(track.id),
                  ),
                );
              }
            }
            if (showAlbums) {
              if (withHeaders) {
                children.add(SectionHeading(t.filterAlbum));
              }
              children.addAll([
                for (final (i, album) in results.albums.indexed)
                  _AlbumCard(album: album, heroTag: 'result-album-$i'),
              ]);
            }
            if (showArtists) {
              if (withHeaders) {
                children.add(SectionHeading(t.filterArtist));
              }
              children.addAll([
                for (final (i, artist) in results.artists.indexed)
                  _ArtistCard(artist: artist, heroTag: 'result-artist-$i'),
              ]);
            }

            if (children.isEmpty) {
              return Center(child: Text(t.searchEmpty));
            }
            return ListView(children: children);
          },
        );
  }
}

// ---------------------------------------------------------------------------
// Section header + artist/album result cards
// ---------------------------------------------------------------------------

class _ArtistCard extends StatelessWidget {
  const _ArtistCard({required this.artist, required this.heroTag});
  final SearchArtist artist;
  final Object heroTag;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Hero(
        tag: heroTag,
        child: CoverArt(
          url: artist.imageUrl,
          size: 56,
          radius: 28,
          fallbackIcon: Icons.person_outline,
        ),
      ),
      title: Text(
        artist.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.title.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        AppLocalizations.of(context).filterArtist,
        style: AppText.caption.copyWith(color: cs.onSurfaceVariant),
      ),
      trailing: Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
      onTap: () => context.push(
        '/search/artist',
        extra: ArtistRouteArgs(
          id: artist.routeId,
          name: artist.name,
          coverUrl: artist.imageUrl,
          heroTag: heroTag,
        ),
      ),
    );
  }
}

class _AlbumCard extends StatelessWidget {
  const _AlbumCard({required this.album, required this.heroTag});
  final SearchAlbum album;
  final Object heroTag;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sub = [
      if (album.artists.isNotEmpty) album.artists,
      if (album.year.isNotEmpty) album.year,
    ].join(' · ');
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
      leading: Hero(
        tag: heroTag,
        child: CoverArt(url: album.imageUrl, size: 56, radius: 12),
      ),
      title: Text(
        album.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.title.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        sub.isEmpty ? AppLocalizations.of(context).filterAlbum : sub,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppText.caption.copyWith(color: cs.onSurfaceVariant),
      ),
      trailing: Icon(Icons.chevron_right, color: cs.onSurfaceVariant),
      onTap: () => context.push(
        '/search/album',
        extra: AlbumRouteArgs(
          id: album.routeId,
          name: album.name,
          artist: album.artists,
          coverUrl: album.imageUrl,
          heroTag: heroTag,
        ),
      ),
    );
  }
}
