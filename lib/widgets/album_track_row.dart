import 'package:flutter/material.dart';

import '../l10n/app_localizations.dart';
import '../models/track.dart';
import '../theme/app_tokens.dart';
import '../utils/service_track_link.dart';
import 'preview_button.dart';

/// One song in an album: position, name, length and what can be done with it.
/// The cover is already at the top of the page, so rows do not repeat it.
class AlbumTrackRow extends StatelessWidget {
  const AlbumTrackRow({
    super.key,
    required this.number,
    required this.track,
    required this.albumArtist,
    required this.downloaded,
    required this.onDownload,
    required this.onCopyLink,
  });

  final int number;
  final Track track;
  final String albumArtist;
  final bool downloaded;
  final VoidCallback onDownload;
  final VoidCallback onCopyLink;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    final link = serviceTrackLink(track);
    final quality = track.qualityBadge;
    final details = [
      if (track.artists.isNotEmpty && track.artists != albumArtist)
        track.artists,
      if (track.durationMs case final ms? when ms > 0) formatTrackLength(ms),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 4, 4, 4),
      child: Row(
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 40),
            child: Text(
              '$number',
              textAlign: TextAlign.center,
              style: tokens.mono
                  .merge(AppText.body)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  track.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.title.copyWith(
                    fontWeight: FontWeight.w700,
                    color: scheme.onSurface,
                  ),
                ),
                if (details.isNotEmpty || quality != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    [if (details.isNotEmpty) details, ?quality].join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.mono
                        .merge(AppText.caption)
                        .copyWith(color: scheme.onSurfaceVariant),
                  ),
                ],
              ],
            ),
          ),
          if (track.hasPreview) PreviewButton(track: track),
          if (downloaded)
            Tooltip(
              message: t.historyDownloaded,
              child: SizedBox.square(
                dimension: 48,
                child: Icon(
                  Icons.download_done,
                  key: const Key('historyDownloaded'),
                  color: scheme.primary,
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.download_outlined),
              tooltip: t.download,
              onPressed: onDownload,
            ),
          if (downloaded || link != null)
            PopupMenuButton<VoidCallback>(
              onSelected: (action) => action(),
              itemBuilder: (_) => [
                if (downloaded)
                  PopupMenuItem(
                    value: onDownload,
                    child: Text(t.trackRedownload),
                  ),
                if (link != null)
                  PopupMenuItem(
                    value: onCopyLink,
                    child: Text(t.copyServiceLink(serviceTrackLinkName(link))),
                  ),
              ],
            )
          else
            const SizedBox(width: 48),
        ],
      ),
    );
  }
}

/// 3:47, or 1:02:09 for an hour and more.
String formatTrackLength(int milliseconds) {
  final total = milliseconds ~/ 1000;
  final seconds = (total % 60).toString().padLeft(2, '0');
  final minutes = total ~/ 60;
  if (minutes < 60) return '$minutes:$seconds';
  return '${minutes ~/ 60}:${(minutes % 60).toString().padLeft(2, '0')}:$seconds';
}
