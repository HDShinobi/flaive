import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers/extensions_provider.dart';
import '../theme/app_tokens.dart';
import '../util/format_progress.dart';
import '../util/queue_view.dart';
import 'cover_lead.dart';
import 'cover_page.dart';
import 'queue_item.dart';
import 'wave_progress.dart';

/// The download running right now, large: how far it is, over its cover.
class QueueLead extends ConsumerWidget {
  const QueueLead({super.key, required this.view});

  final QueueItemView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    final item = view.progress;
    final track = view.track;
    final downloading =
        resolveQueueState(item.status) == QueueItemState.downloading;
    final total = view.totalBytes ?? 0;
    final received = item.bytesReceived;
    final done = total > 0 ? received / total : item.progress;

    String mb(num bytes) => formatMegabytes(bytes, t.localeName);
    final amount = total > 0
        ? '${mb(received)} / ${mb(total)} MB'
        : received > 0
        ? '${mb(received)} MB'
        : '';
    final speed = view.speedBytesPerSec ?? 0;
    final pace = [
      if (speed > 0) '${mb(speed)} MB/s',
      if (view.eta case final eta?) '~${eta.inMinutes}m ${eta.inSeconds % 60}s',
    ].join(' · ');
    final mono = context.tokens.mono
        .merge(AppText.caption)
        .copyWith(color: scheme.onSurface);

    return QueueDismissible(
      itemId: item.itemId,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(28),
          child: Stack(
            children: [
              CoverLead(
                url: track?.coverUrl,
                fallbackIcon: Icons.music_note,
                topShade: 0.35,
                solidBottom: 0,
                artSpace: 116,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      BigText(
                        downloading
                            ? '${(done.clamp(0.0, 1.0) * 100).round()}%'
                            : t.queueStatusFinalizing,
                        style: downloading
                            ? AppText.hero.copyWith(fontSize: 60)
                            : AppText.pageTitle,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        track?.name ?? item.itemId,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.section.copyWith(
                          fontWeight: FontWeight.w800,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (track != null && track.artists.isNotEmpty)
                        Text(
                          track.artists,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.body.copyWith(color: scheme.onSurface),
                        ),
                      const SizedBox(height: 16),
                      WaveProgress(
                        value: downloading && done > 0 ? done : null,
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: Wrap(
                          spacing: 16,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(amount, style: mono),
                            Text(pace, style: mono),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (downloading)
                Positioned(
                  top: 8,
                  right: 8,
                  child: RoundIconButton(
                    icon: Icons.close,
                    tooltip: t.cancel,
                    onPressed: () => unawaited(
                      ref
                          .read(backendBridgeProvider)
                          .cancelDownload(item.itemId)
                          .catchError((_) {}),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
