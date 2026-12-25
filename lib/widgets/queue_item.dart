import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../providers/download_queue_provider.dart';
import '../theme/app_tokens.dart';
import '../util/format_progress.dart';
import '../util/queue_view.dart';
import 'cover_art.dart';
import 'wave_progress.dart';

/// Renders a single [QueueItemView] in the brand card style with a
/// mono status line, optional cover art, and a per-state trailing action.
class QueueItem extends ConsumerWidget {
  const QueueItem({super.key, required this.view});

  final QueueItemView view;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);
    final tokens = context.tokens;
    final scheme = Theme.of(context).colorScheme;

    final item = view.progress;

    // Map status string to a QueueItemState enum for clean dispatch
    final state = resolveQueueState(item.status);

    // Determine colours by state
    final Color statusColor;
    switch (state) {
      case QueueItemState.downloading:
        statusColor = scheme.primary;
      case QueueItemState.finalizing:
        statusColor = scheme.primary;
      case QueueItemState.done:
        statusColor = scheme.primary;
      case QueueItemState.failed:
        statusColor = tokens.down;
      case QueueItemState.cancelled:
      case QueueItemState.queued:
        statusColor = scheme.onSurfaceVariant;
      case QueueItemState.unknown:
        statusColor = scheme.onSurfaceVariant;
    }

    // Build the mono progress status line text
    final String statusLine;
    switch (state) {
      case QueueItemState.downloading:
        statusLine = formatProgressLine(
          doneBytes: item.bytesReceived,
          totalBytes: view.totalBytes,
          speedBytesPerSec: view.speedBytesPerSec,
          eta: view.eta,
          progress: item.progress,
          locale: t.localeName,
        );
      case QueueItemState.finalizing:
        statusLine = t.queueStatusFinalizing;
      case QueueItemState.queued:
        statusLine = t.queueStatusQueued;
      case QueueItemState.failed:
        // Show the backend failure reason when available so issues
        // (auth/token, not found, network) are diagnosable, not opaque.
        statusLine = (view.error != null && view.error!.isNotEmpty)
            ? '${t.queueStatusFailed} · ${view.error}'
            : t.queueStatusFailed;
      case QueueItemState.cancelled:
        statusLine = t.queueStatusCancelled;
      case QueueItemState.done:
        statusLine = view.alreadyInLibrary
            ? t.queueAlreadyInLibrary
            : view.replacedFakeHiRes
            ? t.queueReplacedFakeHiRes
            : t.queueStatusDone;
      case QueueItemState.unknown:
        statusLine = item.status;
    }

    // Winning-provider line, shown only once the download is done. Indicates
    // a fallback when the delivering provider differs from the one the user
    // originally requested.
    String? providerLine;
    if (state == QueueItemState.done &&
        view.resolvedService != null &&
        view.resolvedService!.isNotEmpty) {
      final resolved = view.resolvedService!;
      final requested = view.service;
      providerLine =
          (requested != null && requested.isNotEmpty && requested != resolved)
          ? t.queueDownloadedViaFallback(resolved, requested)
          : t.queueDownloadedVia(resolved);
    }

    // Trailing action
    Widget trailing;
    switch (state) {
      case QueueItemState.downloading:
        trailing = IconButton(
          icon: Icon(Icons.cancel_outlined, color: scheme.primary),
          tooltip: t.cancel,
          onPressed: () =>
              ref.read(downloadQueueProvider.notifier).cancel(item.itemId),
        );
      case QueueItemState.finalizing:
        trailing = const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        );
      case QueueItemState.failed || QueueItemState.cancelled:
        final failed = state == QueueItemState.failed;
        // Retry via the persistent queue controller (removes old entry,
        // re-enqueues the track from scratch).
        trailing = IconButton(
          icon: Icon(
            Icons.refresh,
            color: failed ? tokens.down : scheme.onSurfaceVariant,
          ),
          tooltip: failed ? t.queueStatusFailed : t.queueStatusCancelled,
          onPressed: () =>
              ref.read(downloadQueueProvider.notifier).retry(item.itemId),
        );
      case QueueItemState.done:
        trailing =
            view.alreadyInLibrary &&
                ref
                        .watch(canDownloadAnywayProvider(item.itemId))
                        .asData
                        ?.value ==
                    true
            ? IconButton(
                icon: Icon(Icons.download_outlined, color: scheme.primary),
                tooltip: t.queueDownloadAnyway,
                onPressed: () => ref
                    .read(downloadQueueProvider.notifier)
                    .downloadAnyway(item.itemId),
              )
            : Icon(Icons.check_circle_outline, color: scheme.primary);
      case QueueItemState.queued:
        trailing = Icon(Icons.schedule, color: tokens.muted2);
      case QueueItemState.unknown:
        trailing = Icon(Icons.help_outline, color: tokens.muted2);
    }

    final active =
        state == QueueItemState.downloading ||
        state == QueueItemState.finalizing;
    final quality = view.format ?? view.track?.qualityBadge;

    return QueueDismissible(
      itemId: item.itemId,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
        child: Row(
          children: [
            CoverArt(
              url: view.track?.coverUrl,
              size: 52,
              radius: 12,
              fallbackIcon: Icons.music_note,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          // The item id stands in until the track is known.
                          view.track?.name ?? item.itemId,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.title.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurface,
                          ),
                        ),
                      ),
                      if (quality != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          key: const Key('qualityBadge'),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.surface3,
                            borderRadius: BorderRadius.circular(AppRadius.xs),
                          ),
                          child: Text(
                            quality,
                            style: tokens.mono
                                .merge(AppText.badge)
                                .copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (active) ...[
                    const SizedBox(height: 6),
                    WaveProgress(
                      height: 14,
                      // Unknown while no bytes have landed or tags are written.
                      value:
                          state == QueueItemState.downloading &&
                              item.progress > 0
                          ? item.progress
                          : null,
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    statusLine,
                    // Allow a couple of lines so a failure reason is readable.
                    maxLines: state == QueueItemState.failed ? 3 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.mono
                        .merge(AppText.caption)
                        .copyWith(color: statusColor),
                  ),
                  if (providerLine != null) ...[
                    const SizedBox(height: 2),
                    Text(
                      providerLine,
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
            const SizedBox(width: 4),
            SizedBox.square(dimension: 48, child: Center(child: trailing)),
          ],
        ),
      ),
    );
  }
}

/// Swipe towards the start to cancel a download and take it off the list.
class QueueDismissible extends ConsumerWidget {
  const QueueDismissible({
    super.key,
    required this.itemId,
    required this.child,
  });

  final String itemId;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = context.tokens;
    return Dismissible(
      key: ValueKey(itemId),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: tokens.downSoft,
        child: Icon(Icons.delete_sweep_outlined, color: tokens.down),
      ),
      onDismissed: (_) =>
          ref.read(downloadQueueProvider.notifier).remove(itemId),
      child: child,
    );
  }
}

enum QueueItemState {
  downloading,
  finalizing,
  done,
  failed,
  cancelled,
  queued,
  unknown,
}

QueueItemState resolveQueueState(String status) {
  final s = status.toLowerCase();
  if (s.contains('cancel')) return QueueItemState.cancelled;
  if (s.contains('download')) return QueueItemState.downloading;
  // Backend reports "metadata" while writing tags/cover after the bytes land.
  if (s.contains('metadata') ||
      s.contains('finaliz') ||
      s.contains('process') ||
      s.contains('writ')) {
    return QueueItemState.finalizing;
  }
  if (s.contains('complet') || s.contains('done') || s.contains('success')) {
    return QueueItemState.done;
  }
  if (s.contains('fail') || s.contains('error')) return QueueItemState.failed;
  if (s.contains('queue') || s.contains('pending') || s.contains('wait')) {
    return QueueItemState.queued;
  }
  return QueueItemState.unknown;
}
