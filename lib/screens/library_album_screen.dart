import 'dart:async';

import '../providers/batch_re_enrich_provider.dart';
import '../providers/library_busy_provider.dart';
import '../widgets/batch_re_enrich_panel.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/providers/library_provider.dart';
import 'package:lossless_music_download/theme/app_tokens.dart';
import 'package:lossless_music_download/widgets/cover_page.dart';
import 'package:lossless_music_download/widgets/library_track_tile.dart';

/// Route arguments for [LibraryAlbumScreen] (`/library/album`).
class LibraryAlbumRouteArgs {
  const LibraryAlbumRouteArgs({
    required this.artistName,
    required this.albumName,
    this.heroTag,
  });
  final String artistName;
  final String albumName;

  /// Matches the cover that was tapped, so it grows into the album's header.
  final Object? heroTag;
}

/// The tracks of one downloaded album, in album order. Mirrors upstream
/// SpotiFLAC's DownloadedAlbumScreen lookup: match on artist+album
/// case-insensitively, sort by disc, then track number (untagged last),
/// then title.
List<LibraryEntry> albumTracksFor(
  List<LibraryEntry> all,
  String artistName,
  String albumName,
) {
  final key = '${albumName.toLowerCase()}|${artistName.toLowerCase()}';
  String titleOf(LibraryEntry e) => e.title ?? e.name;
  return all.where((e) {
    if (e.albumName == null) return false;
    return '${e.albumName!.toLowerCase()}|${(e.artistName ?? '').toLowerCase()}' == key;
  }).toList()
    ..sort((a, b) {
      final aDisc = a.discNumber ?? 1;
      final bDisc = b.discNumber ?? 1;
      if (aDisc != bDisc) return aDisc.compareTo(bDisc);
      final aNum = a.trackNumber ?? 999;
      final bNum = b.trackNumber ?? 999;
      if (aNum != bNum) return aNum.compareTo(bNum);
      return titleOf(a).toLowerCase().compareTo(titleOf(b).toLowerCase());
    });
}

/// Groups album-ordered [tracks] by disc number (null → disc 1), keys sorted.
Map<int, List<LibraryEntry>> groupTracksByDisc(List<LibraryEntry> tracks) {
  final groups = <int, List<LibraryEntry>>{};
  for (final track in tracks) {
    groups.putIfAbsent(track.discNumber ?? 1, () => []).add(track);
  }
  final sortedKeys = groups.keys.toList()..sort();
  return {for (final k in sortedKeys) k: groups[k]!};
}

class LibraryAlbumScreen extends ConsumerWidget {
  const LibraryAlbumScreen({
    super.key,
    required this.artistName,
    required this.albumName,
    this.heroTag,
  });

  final String artistName;
  final String albumName;
  final Object? heroTag;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final asyncEntries = ref.watch(libraryProvider);
    final libraryBusy = ref.watch(libraryBusyProvider);

    final tracks = switch (asyncEntries.value) {
      final entries? => albumTracksFor(entries, artistName, albumName),
      null => const <LibraryEntry>[],
    };
    final discs = groupTracksByDisc(tracks);

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: const BatchReEnrichPanel(),
      body: CoverPage(
        title: albumName,
        path: tracks.map((entry) => entry.coverPath).nonNulls.firstOrNull,
        heroTag: heroTag,
        solidBottom: 0,
        actions: [
          RoundIconButton(
            icon: Icons.auto_fix_high,
            tooltip: libraryBusy ? t.libraryBusyHint : t.batchRefreshAlbum,
            onPressed: libraryBusy || !asyncEntries.hasValue
                ? null
                : () => unawaited(
                    ref.read(batchReEnrichProvider.notifier).start(tracks),
                  ),
          ),
        ],
        lead: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LeadTitle(albumName),
            if (artistName.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                artistName,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.title.copyWith(
                  fontWeight: FontWeight.w600,
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ],
            if (tracks.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                [
                  t.albumTrackCount(tracks.length),
                  ...tracks.map((e) => e.format).toSet(),
                ].join(' · '),
                style: context.tokens.mono
                    .merge(AppText.body)
                    .copyWith(color: Theme.of(context).colorScheme.onSurface),
              ),
            ],
            const SizedBox(height: 20),
          ],
        ),
        slivers: [
          if (tracks.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: asyncEntries.when(
                  loading: () => const CircularProgressIndicator(),
                  error: (e, _) => Text(t.libraryError),
                  data: (_) => Text(t.libraryEmpty),
                ),
              ),
            )
          else
            for (final disc in discs.entries) ...[
              if (discs.length > 1)
                SliverToBoxAdapter(child: _DiscSeparator(number: disc.key)),
              SliverList.builder(
                itemCount: disc.value.length,
                itemBuilder: (context, i) => LibraryTrackTile(
                  entry: disc.value[i],
                  inAlbum: true,
                  onTap: () =>
                      context.push('/library/verified', extra: disc.value[i]),
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _DiscSeparator extends StatelessWidget {
  const _DiscSeparator({required this.number});
  final int number;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
      child: Row(
        children: [
          Icon(Icons.album, size: 15, color: cs.onSurfaceVariant),
          const SizedBox(width: 6),
          Text(
            t.discLabel(number),
            style: tt.labelMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
