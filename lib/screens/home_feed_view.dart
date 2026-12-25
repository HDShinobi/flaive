import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../l10n/app_localizations.dart';
import '../models/home_feed.dart';
import '../models/track.dart';
import '../theme/app_tokens.dart';
import '../widgets/cover_art.dart';
import '../widgets/cover_lead.dart';
import '../widgets/cover_page.dart';
import 'album_screen.dart';
import 'artist_screen.dart';

typedef TrackDownload = void Function(BuildContext context, Track track);

/// The item that leads the Search page: the first one with a cover, and the
/// title of the section it came from. Null when the feed has no covers.
({HomeFeedItem item, String section})? leadFeedItem(
  List<HomeFeedSection> sections,
) {
  for (final section in sections) {
    for (final item in section.items) {
      if (_kinds.contains(item.type) && (item.coverUrl ?? '').isNotEmpty) {
        return (item: item, section: section.title);
      }
    }
  }
  return null;
}

const _kinds = {'track', 'album', 'artist', 'playlist'};

/// Opens an album, artist or playlist, or starts downloading a track.
void _open(
  BuildContext context,
  HomeFeedItem item,
  TrackDownload onDownload,
  Object heroTag,
) {
  switch (item.type) {
    case 'track':
      onDownload(context, item.toTrack());
    case 'album' || 'playlist':
      context.push(
        '/search/album',
        extra: AlbumRouteArgs(
          id: item.routeId,
          name: item.name,
          artist: item.artists,
          coverUrl: item.coverUrl,
          resourceType: item.type,
          heroTag: heroTag,
        ),
      );
    case 'artist':
      context.push(
        '/search/artist',
        extra: ArtistRouteArgs(
          id: item.routeId,
          name: item.name,
          coverUrl: item.coverUrl,
          heroTag: heroTag,
        ),
      );
  }
}

class HomeFeedView extends StatelessWidget {
  const HomeFeedView({
    super.key,
    required this.sections,
    required this.onDownload,
  });

  final List<HomeFeedSection> sections;
  final TrackDownload onDownload;

  @override
  Widget build(BuildContext context) {
    final lead = leadFeedItem(sections);
    final padding = MediaQuery.paddingOf(context);
    return ListView(
      padding: EdgeInsets.only(
        top: lead == null ? padding.top : 0,
        bottom: padding.bottom + 16,
      ),
      children: [
        if (lead != null)
          _FeedLead(
            item: lead.item,
            section: lead.section,
            onDownload: onDownload,
          ),
        for (final (s, section) in sections.indexed)
          ..._row(context, s, section, lead?.item),
      ],
    );
  }

  List<Widget> _row(
    BuildContext context,
    int index,
    HomeFeedSection section,
    HomeFeedItem? lead,
  ) {
    final items = section.items
        .where((item) => !identical(item, lead))
        .toList();
    if (items.isEmpty) return const [];
    return [
      SectionHeading(section.title),
      SizedBox(
        height: _FeedCard.side + 8 + MediaQuery.textScalerOf(context).scale(40),
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 20),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (_, i) => _FeedCard(
            item: items[i],
            heroTag: 'feed-$index-$i',
            onDownload: onDownload,
          ),
        ),
      ),
    ];
  }
}

class _FeedLead extends StatelessWidget {
  const _FeedLead({
    required this.item,
    required this.section,
    required this.onDownload,
  });

  static const _heroTag = 'feed-lead';

  final HomeFeedItem item;
  final String section;
  final TrackDownload onDownload;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final media = MediaQuery.of(context);
    final byWidth = media.size.width * 0.34;
    final byHeight = media.size.height * 0.16;
    final isTrack = item.type == 'track';
    void open() => _open(context, item, onDownload, _heroTag);

    return GestureDetector(
      onTap: open,
      child: CoverLead(
        url: item.coverUrl,
        heroTag: isTrack ? null : _heroTag,
        alignment: item.type == 'artist'
            ? Alignment.topCenter
            : Alignment.center,
        // The page title and search field lie on the cover.
        topShade: kTextShade,
        topHold: media.viewPadding.top + kToolbarHeight,
        solidBottom: 28,
        // The page header is already part of the top padding.
        artSpace: media.padding.top + (byWidth < byHeight ? byWidth : byHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (section.isNotEmpty)
                Text(
                  section,
                  style: AppText.body.copyWith(color: scheme.onSurface),
                ),
              LeadTitle(item.name, large: true),
              if (item.artists.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  item.artists,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title.copyWith(
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurface,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 50),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                ),
                onPressed: open,
                icon: Icon(
                  isTrack ? Icons.download_outlined : Icons.arrow_forward,
                ),
                label: Text(switch (item.type) {
                  'album' => t.feedOpenAlbum,
                  'artist' => t.feedOpenArtist,
                  'playlist' => t.feedOpenPlaylist,
                  _ => t.download,
                }),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeedCard extends StatelessWidget {
  const _FeedCard({
    required this.item,
    required this.heroTag,
    required this.onDownload,
  });

  static const side = 152.0;

  final HomeFeedItem item;
  final Object heroTag;
  final TrackDownload onDownload;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isArtist = item.type == 'artist';
    final cover = CoverArt(
      url: item.coverUrl,
      size: side,
      radius: isArtist ? side / 2 : 16,
      alignment: isArtist ? Alignment.topCenter : Alignment.center,
      fallbackIcon: isArtist ? Icons.person_outline : Icons.album_outlined,
    );
    return SizedBox(
      width: side,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _open(context, item, onDownload, heroTag),
        child: Column(
          crossAxisAlignment: isArtist
              ? CrossAxisAlignment.center
              : CrossAxisAlignment.start,
          children: [
            if (item.type == 'track')
              cover
            else
              Hero(tag: heroTag, child: cover),
            const SizedBox(height: 8),
            Text(
              item.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.body.copyWith(
                height: 1.35,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
              ),
            ),
            if (!isArtist && item.artists.isNotEmpty)
              Text(
                item.artists,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.caption.copyWith(
                  height: 1.35,
                  color: scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Still shapes in place of the feed while it loads.
class HomeFeedSkeleton extends StatelessWidget {
  const HomeFeedSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    Widget block(double width, double height, double radius) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.tokens.surface2,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
    return Semantics(
      label: AppLocalizations.of(context).loading,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, top + 24, 0, 0),
        children: [
          Align(alignment: Alignment.centerLeft, child: block(230, 44, 12)),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: block(130, 18, 9)),
          const SizedBox(height: 40),
          Align(alignment: Alignment.centerLeft, child: block(170, 24, 12)),
          const SizedBox(height: 16),
          SizedBox(
            height: _FeedCard.side,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 4,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (_, _) => block(_FeedCard.side, _FeedCard.side, 16),
            ),
          ),
        ],
      ),
    );
  }
}
