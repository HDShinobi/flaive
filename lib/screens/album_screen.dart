import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/cover_reference.dart';
import '../utils/service_track_link.dart';
import '../l10n/app_localizations.dart';
import '../models/track.dart';
import '../providers/download_dir_provider.dart';
import '../services/download_paths.dart';
import '../services/m3u_playlist_service.dart';
import '../providers/download_history_provider.dart';
import '../providers/download_options_provider.dart';
import '../services/backend_bridge.dart';
import '../providers/download_queue_provider.dart';
import '../providers/extensions_provider.dart';
import '../theme/app_tokens.dart';
import '../widgets/album_track_row.dart';
import '../widgets/cover_page.dart';
import '../widgets/download_sheet.dart';
import '../widgets/track_tile.dart';

// ---------------------------------------------------------------------------
// Route args — passed via GoRouter `extra`
// ---------------------------------------------------------------------------
class AlbumRouteArgs {
  const AlbumRouteArgs({
    required this.id,
    required this.name,
    required this.artist,
    this.coverUrl,
    this.resourceType = 'album',
    this.heroTag,
  });
  final String id;
  final String name;
  final String artist;
  final String? coverUrl;

  /// 'album' (default) or 'playlist' — selects the metadata resource type and
  /// the Spotify URL path. A playlist shows the same tracklist UI as an album.
  final String resourceType;

  /// Matches the cover that was tapped, so it grows into this page's header.
  final Object? heroTag;
}

// ---------------------------------------------------------------------------
// Result model
// ---------------------------------------------------------------------------
class AlbumData {
  const AlbumData({
    required this.name,
    required this.artist,
    this.coverUrl,
    required this.tracks,
  });
  final String name;
  final String artist;
  final String? coverUrl;
  final List<Track> tracks;
}

/// Builds [AlbumData] from a provider metadata result (the shape returned by
/// `getProviderMetadata(provider, 'album', id)`): a `track_list` (or `tracks`)
/// array plus an optional `album_info` map. Missing fields fall back to [args].
AlbumData albumFromProviderMetadata(
  Map<String, dynamic> result,
  AlbumRouteArgs args,
) {
  final info = result['album_info'] as Map<String, dynamic>? ?? const {};
  final rawTracks =
      (result['track_list'] ?? result['tracks']) as List? ?? const [];
  final separator = args.id.indexOf(':');
  final provider = separator > 0 ? args.id.substring(0, separator) : null;
  final playlistInfo = result['playlist_info'];
  final playlistCover = args.resourceType == 'playlist' && playlistInfo is Map
      ? normalizeCoverReference(playlistInfo['cover_url'])
      : null;
  final tracks = rawTracks.whereType<Map<String, dynamic>>().map((track) {
    return Track.fromJson({
      ...track,
      if (_providerId(track['provider_id']) == null &&
          !((track['id']?.toString() ?? '').contains(':')))
        'provider_id': provider,
      // The engine uses the playlist image when a row had no artwork.
      // Recover the track's own album art before using that row to download.
      if (playlistCover != null)
        for (final key in ['cover_url', 'images'])
          if (normalizeCoverReference(track[key]) == playlistCover) key: null,
    });
  }).toList();
  return AlbumData(
    name: result['name']?.toString() ?? info['name']?.toString() ?? args.name,
    artist: result['artists']?.toString() ??
        result['artist']?.toString() ??
        info['artists']?.toString() ??
        info['artist']?.toString() ??
        args.artist,
    coverUrl: normalizeCoverReference(result['cover_url']) ??
        normalizeCoverReference(result['images']) ??
        normalizeCoverReference(info['cover_url']) ??
        normalizeCoverReference(info['images']) ??
        args.coverUrl,
    tracks: tracks,
  );
}

/// Builds [AlbumData] from a Spotify `handleUrl` result. Only `album`/`playlist`
/// results carry a track list; anything else yields an empty track list.
AlbumData albumFromSpotifyResult(
  Map<String, dynamic> result,
  AlbumRouteArgs args,
) {
  final type = result['type']?.toString() ?? '';
  List<Track> tracks = [];
  if ((type == 'album' || type == 'playlist') && result['tracks'] is List) {
    tracks = (result['tracks'] as List)
        .whereType<Map<String, dynamic>>()
        .map((track) => Track.fromJson({
          ...track,
          if (_providerId(track['provider_id']) == null &&
              !((track['id']?.toString() ?? '').contains(':')))
            'provider_id': result['extension_id'],
        }))
        .toList();
  }
  return AlbumData(
    name: result['name']?.toString() ?? args.name,
    artist: result['artist']?.toString() ??
        result['artists']?.toString() ??
        args.artist,
    coverUrl: normalizeCoverReference(result['images']) ??
        normalizeCoverReference(result['cover_url']) ??
        args.coverUrl,
    tracks: tracks,
  );
}

// ---------------------------------------------------------------------------
// FutureProvider family — cached per album ID.
//
// A `provider:id` argument (e.g. "deezer:123") is resolved through the
// provider's metadata API, mirroring ArtistScreen. A bare id is treated as a
// Spotify album and resolved through handleUrl.
// ---------------------------------------------------------------------------
/// Resolves an album/playlist's tracks. A `provider:id` argument goes through
/// the provider's metadata API for [AlbumRouteArgs.resourceType] ('album' or
/// 'playlist'); a bare id is treated as a Spotify resource of that type and
/// resolved via handleUrl. Extracted for testability.
Future<AlbumData> resolveAlbumData(
  BackendBridge bridge,
  AlbumRouteArgs args,
) async {
  final fallback = AlbumData(
    name: args.name,
    artist: args.artist,
    coverUrl: args.coverUrl,
    tracks: const [],
  );
  final type = args.resourceType;

  final colon = args.id.indexOf(':');
  if (colon > 0) {
    final provider = args.id.substring(0, colon);
    final rawId = args.id.substring(colon + 1);
    final result = await bridge.getProviderMetadata(provider, type, rawId);
    return result == null ? fallback : albumFromProviderMetadata(result, args);
  }

  final result =
      await bridge.handleUrl('https://open.spotify.com/$type/${args.id}');
  return result == null ? fallback : albumFromSpotifyResult(result, args);
}

String? _providerId(Object? value) {
  if (value is! String) return null;
  final id = value.trim();
  return id.isEmpty || id.toLowerCase() == 'null' ? null : id;
}

Track albumDownloadTrack(Track track, String resourceType, String? headerCover) {
  if (resourceType != 'album' || normalizeCoverReference(track.coverUrl) != null) {
    return track;
  }
  final cover = normalizeRemoteCover(headerCover);
  return cover == null ? track : track.withCover(cover);
}

final _albumDataProvider =
    FutureProvider.family<AlbumData, AlbumRouteArgs>((ref, args) =>
        resolveAlbumData(ref.read(backendBridgeProvider), args));

/// findBatch preserves input order and returns only history with existing files.
final playlistExportEntriesProvider = FutureProvider.autoDispose.family<
    List<({String path, String artist, String title, int durationSec})>, HistoryLookupBatch>((ref, batch) async {
  ref.watch(historyRevisionProvider);
  final db = await ref.watch(historyDatabaseProvider.future);
  final matches = await db.findBatch(batch.tracks);
  return [
    for (var i = 0; i < matches.length; i++)
      if (matches[i] != null)
        (path: matches[i]!.filePath, artist: batch.tracks[i].artists,
         title: batch.tracks[i].name, durationSec: (batch.tracks[i].durationMs ?? 0) ~/ 1000),
  ];
});

// ---------------------------------------------------------------------------
// AlbumScreen
// ---------------------------------------------------------------------------
class AlbumScreen extends ConsumerWidget {
  const AlbumScreen({super.key, required this.args});

  final AlbumRouteArgs args;

  Future<void> _onDownload(
    BuildContext context,
    WidgetRef ref,
    Track track,
    String playlistTitle,
  ) async {
    final playlistName = args.resourceType == 'playlist' ? playlistTitle : null;
    final queue = ref.read(downloadQueueProvider.notifier);
    final askBefore = ref.read(askBeforeDownloadProvider);
    if (!askBefore) {
      await showDownloadAdmission(context,
        queue.enqueue(track, playlistName: playlistName), showStarted: false);
      return;
    }
    final sources = ref
            .read(extensionsProvider)
            .value
            ?.where((e) => e.enabled && e.hasDownloadProvider)
            .toList() ??
        [];
    if (!context.mounted) return;
    final choice = await showDownloadSheet(context, track: track, sources: sources);
    if (!context.mounted || choice == null) return;
    await showDownloadAdmission(context, queue.enqueue(track,
      service: choice.sourceId, quality: choice.quality, playlistName: playlistName),
      showStarted: false);
  }

  Future<void> _downloadAll(
    BuildContext context,
    WidgetRef ref,
    AlbumData data,
  ) async {
    final tracks = data.tracks;
    if (tracks.isEmpty) return;
    final sources = ref
            .read(extensionsProvider)
            .value
            ?.where((e) => e.enabled && e.hasDownloadProvider)
            .toList() ??
        [];
    if (!context.mounted) return;
    final choice = await showDownloadSheet(
      context,
      track: tracks.first,
      batch: tracks,
      sources: sources,
    );
    if (!context.mounted || choice == null) return;
    final queue = ref.read(downloadQueueProvider.notifier);
    final result = await queue.enqueueBatch(
      tracks.map((track) => albumDownloadTrack(track, args.resourceType, data.coverUrl)),
      service: choice.sourceId,
      quality: choice.quality,
      playlistName: args.resourceType == 'playlist' ? data.name : null,
    );
    if (!context.mounted) return;
    showBatchDownloadResult(context, result);
  }

  Future<void> _exportM3u8(BuildContext context, WidgetRef ref, AlbumData data) async {
    final t = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      // Refresh file existence at click time as files can be deleted externally.
      final batch = HistoryLookupBatch(data.tracks);
      ref.invalidate(playlistExportEntriesProvider(batch));
      final entries = await ref.read(playlistExportEntriesProvider(batch).future);
      if (!context.mounted) return;
      if (entries.isEmpty) {
        messenger.showSnackBar(SnackBar(content: Text(t.noTracksFound)));
        return;
      }
      final root = await ref.read(downloadDirProvider.future);
      if (!context.mounted) return;
      await ref.read(folderRulesReadyProvider.future);
      if (!context.mounted) return;
      final folders = ref.read(folderRulesProvider).createPlaylistFolder;
      final directory = folders ? '$root/${sanitizePlaylistFolder(data.name)}' : root;
      await M3uPlaylistService.write(playlistName: data.name, entries: entries, m3uDir: directory);
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(t.playlistExportDone(entries.length, data.tracks.length))));
    } catch (error) {
      debugPrint('[PlaylistExport] $error');
      if (!context.mounted) return;
      messenger.showSnackBar(SnackBar(content: Text(t.playlistExportFailed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_albumDataProvider(args));
    final data = async.value;
    final scheme = Theme.of(context).colorScheme;
    final title = data?.name ?? args.name;
    final artist = data?.artist ?? args.artist;

    return Scaffold(
      body: CoverPage(
        title: title,
        url: data?.coverUrl ?? args.coverUrl,
        heroTag: args.heroTag,
        lead: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LeadTitle(title),
            if (artist.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                artist,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.title.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurface,
                ),
              ),
            ],
            if (data != null && data.tracks.isNotEmpty)
              ..._summary(context, ref, data),
            const SizedBox(height: 12),
          ],
        ),
        slivers: [
          if (data != null && data.tracks.isNotEmpty)
            _tracks(context, ref, data)
          else
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: async.when(
                    loading: () => const CircularProgressIndicator(),
                    error: (e, _) => Text('$e', textAlign: TextAlign.center),
                    data: (_) =>
                        Text(AppLocalizations.of(context).noTracksFound),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  List<Widget> _summary(BuildContext context, WidgetRef ref, AlbumData data) {
    final t = AppLocalizations.of(context);
    final facts = [
      ?albumYear(data.tracks, args.resourceType),
      t.albumTrackCount(data.tracks.length),
      if (albumMinutes(data.tracks) case final minutes?)
        t.albumMinutes(minutes),
    ];
    final playlist = args.resourceType == 'playlist';
    final canExport =
        playlist &&
        ref
                .watch(
                  playlistExportEntriesProvider(
                    HistoryLookupBatch(data.tracks),
                  ),
                )
                .value
                ?.isNotEmpty ==
            true;

    return [
      const SizedBox(height: 6),
      Text(
        facts.join(' · '),
        style: context.tokens.mono
            .merge(AppText.body)
            .copyWith(color: Theme.of(context).colorScheme.onSurface),
      ),
      const SizedBox(height: 16),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 54)),
          onPressed: () => _downloadAll(context, ref, data),
          icon: const Icon(Icons.download_outlined),
          label: Text(t.downloadAll),
        ),
      ),
      if (playlist) ...[
        const SizedBox(height: 8),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
            onPressed: canExport ? () => _exportM3u8(context, ref, data) : null,
            icon: const Icon(Icons.playlist_play),
            label: Text(t.exportM3u8),
          ),
        ),
      ],
    ];
  }

  Widget _tracks(BuildContext context, WidgetRef ref, AlbumData data) {
    final downloaded =
        ref
            .watch(downloadedTracksProvider(HistoryLookupBatch(data.tracks)))
            .value ??
        const <String>{};
    // Track numbers restart on every disc, so a box set is counted through.
    final discs = data.tracks.map((track) => track.discNumber ?? 1).toSet();
    return SliverList.builder(
      itemCount: data.tracks.length,
      itemBuilder: (context, i) {
        final track = data.tracks[i];
        final done = downloaded.contains(historyLookupKey(track));
        void download() => _onDownload(context, ref, track, data.name);
        void copyLink() => copyServiceTrackLink(context, track);
        // Playlist songs come from different albums, so they keep a cover.
        return args.resourceType == 'playlist'
            ? TrackTile(
                track: track,
                onCopyLink: copyLink,
                downloaded: done,
                qualityHint: track.qualityBadge,
                onDownload: download,
              )
            : AlbumTrackRow(
                number: discs.length > 1
                    ? i + 1
                    : track.trackNumber ?? i + 1,
                track: track,
                albumArtist: data.artist,
                downloaded: done,
                onDownload: download,
                onCopyLink: copyLink,
              );
      },
    );
  }
}

/// Release year shared by an album's songs. A playlist has none.
@visibleForTesting
String? albumYear(List<Track> tracks, String resourceType) {
  if (resourceType != 'album') return null;
  for (final track in tracks) {
    final year = RegExp(r'^\d{4}').stringMatch(track.releaseDate ?? '');
    if (year != null) return year;
  }
  return null;
}

/// Total length in minutes, or null when any song does not say how long it is.
@visibleForTesting
int? albumMinutes(List<Track> tracks) {
  var total = 0;
  for (final track in tracks) {
    final ms = track.durationMs ?? 0;
    if (ms <= 0) return null;
    total += ms;
  }
  return total == 0 ? null : (total / 60000).ceil();
}
