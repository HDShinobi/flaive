import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../theme/app_tokens.dart';
import '../widgets/brand_mark.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';

import '../models/installed_extension.dart';
import '../models/download_progress.dart';
import '../providers/download_queue_provider.dart';
import '../providers/downloads_provider.dart';
import '../providers/extensions_provider.dart';
import '../util/queue_view.dart';
import '../widgets/queue_item.dart';
import '../widgets/queue_lead.dart';
import '../utils/import_link.dart';

class QueueScreen extends ConsumerWidget {
  const QueueScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = AppLocalizations.of(context);

    // Keep the backend poll alive while this screen is visible.
    ref.watch(downloadsProvider);

    // Watch the client-side persistent queue.
    final entries = ref.watch(downloadQueueProvider);
    final extensions = entries.any((e) => e.status == 'failed' && e.providersTried == 1)
        ? ref.watch(extensionsProvider).value
        : null;
    final sourceNames = <String, String>{
      if (extensions != null)
        for (final extension in extensions) extension.id: extension.displayName,
    };

    final reason = ref.watch(queuePauseReasonProvider);
    final controller = ref.read(downloadQueueProvider.notifier);
    final Widget body;
    if (entries.isEmpty) {
      body = Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainer,
                  borderRadius: BorderRadius.circular(28),
                ),
                alignment: Alignment.center,
                child: BrandMark(size: 56, color: context.tokens.muted2),
              ),
              const SizedBox(height: AppSpace.xl),
              Text(
                t.queueEmptyTitle,
                style: AppText.heading,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                t.queueEmptyBody,
                style: AppText.body.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpace.xl),
              FilledButton(
                onPressed: () =>
                    StatefulNavigationShell.of(context).goBranch(0),
                child: Text(t.queueEmptyAction),
              ),
            ],
          ),
        ),
      );
    } else {
      // The running download comes first, large, wherever it sits in the queue.
      final lead = entries
          .where(
            (e) => switch (resolveQueueState(e.status)) {
              QueueItemState.downloading || QueueItemState.finalizing => true,
              _ => false,
            },
          )
          .firstOrNull;
      final rows = [
        for (final e in entries)
          if (e.itemId != lead?.itemId) e,
      ];
      body = ListView.builder(
        itemCount: rows.length + (lead == null ? 0 : 1),
        itemBuilder: (context, index) {
          if (lead != null && index == 0) {
            return QueueLead(view: _viewOf(lead, t, sourceNames));
          }
          final e = rows[lead == null ? index : index - 1];
          return QueueItem(view: _viewOf(e, t, sourceNames));
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(t.tabQueue, style: AppText.pageTitle),
        actions: [
          IconButton(
            tooltip: reason == 'paused' ? t.queueResume : t.queuePause,
            icon: Icon(reason == 'paused' ? Icons.play_arrow : Icons.pause),
            onPressed: entries.isEmpty
                ? null
                : reason == 'paused'
                ? controller.resume
                : controller.pause,
          ),
          PopupMenuButton<String>(
            onSelected: (value) => value == 'clear'
                ? controller.clearCompleted()
                : controller.retryAllFailed(),
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'clear',
                enabled: entries.any((e) => e.status == 'done'),
                child: Text(t.queueClearCompleted),
              ),
              PopupMenuItem(
                value: 'retry',
                enabled: entries.any((e) => e.status == 'failed'),
                child: Text(t.queueRetryAllFailed),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          if (reason != null)
            ListTile(
              leading: Icon(
                reason == 'waiting_wifi'
                    ? Icons.wifi_off
                    : Icons.pause_circle_outline,
              ),
              title: Text(
                reason == 'waiting_wifi' ? t.queueWaitingWifi : t.queuePaused,
              ),
            ),
          Expanded(child: body),
        ],
      ),
    );
  }

  String? _extension(String? path) => path == null
      ? null
      : RegExp(r'\.([A-Za-z0-9]{2,5})$').firstMatch(path)?.group(1)?.toUpperCase();

  /// The engine reports these as bare codes.
  String? _serverRefusal(AppLocalizations t, String? type) => switch (type) {
        'server_busy' => t.queueServerBusy,
        'clock_skew' => t.queueClockSkew,
        'rate_limited' => t.queueRateLimited,
        'transfer_pending' => t.queueTransferPending,
        _ => null,
      };

  QueueItemView _viewOf(
    DownloadEntry e,
    AppLocalizations t,
    Map<String, String> sourceNames,
  ) {
    final count = e.providersTried ?? 0;
    final source = (e.verificationService ?? e.service)?.trim();
    final imported = e.track.importSource != null;
    final fromArchive =
        (e.resolvedService ?? e.service) == kArchiveExtensionId;
    var error = imported
        ? importErrorText(t, e.errorType) ?? e.error
        : _serverRefusal(t, e.errorType) ?? e.error;
    final streamOnly =
        fromArchive && (error?.contains('allows streaming only') ?? false);
    if (streamOnly) {
      error = t.archiveStreamOnly;
    } else if (e.status == 'failed' && count > 0) {
      final onlySource = count == 1 && source != null && source.isNotEmpty
          ? sourceNames[source] ?? source
          : null;
      // The engine files a rejected wrong-length file under not_found too, but
      // "not found" would hide that a source did have the song.
      final wrongLength =
          error?.contains('Audio duration mismatch') ?? false;
      if (e.errorType == 'not_found' && !wrongLength) {
        error = onlySource == null
            ? t.queueNotFoundOnSources(count)
            : t.queueNotFoundOnProvider(onlySource);
      } else {
        error = [
          if (error != null && error.isNotEmpty) error,
          if (onlySource == null)
            t.queueSourcesTried(count)
          else
            t.queueTriedProvider(onlySource),
        ].join(' · ');
      }
    }
    // Both sides alike: the row compares them to tell a fallback.
    String? name(String? id) =>
        id == kArchiveExtensionId ? sourceNames[id] ?? id : id;
    return QueueItemView(
      progress: DownloadProgress(
        itemId: e.itemId,
        status: e.status,
        progress: e.progress,
        bytesReceived: e.bytesReceived,
      ),
      track: e.track,
      totalBytes: e.totalBytes,
      speedBytesPerSec: e.speedBytesPerSec,
      eta: e.eta,
      error: error,
      alreadyInLibrary: e.alreadyInLibrary,
      replacedFakeHiRes: e.replacedFakeHiRes,
      service: name(e.service),
      resolvedService: imported && e.resolvedService != null
          ? importServiceName(e.resolvedService!)
          : name(e.resolvedService),
      // The badge names the item's best file; the chosen quality may differ.
      format: fromArchive && e.status == 'done' ? _extension(e.filePath) : null,
    );
  }
}
