import 'dart:async';

import '../providers/download_queue_provider.dart';
import 'extension_auth_launcher.dart';

/// The extension whose signed-session challenge must be completed for [entry]
/// to succeed: the backend-reported service when present (the error may come
/// from a fallback provider such as qobuz-web), else the chosen source.
/// Null when the failure is not a verification error.
String? verificationTargetFor(DownloadEntry entry) {
  if (!failureNeedsVerification(
      errorType: entry.errorType, error: entry.error)) {
    return null;
  }
  final target = (entry.verificationService ?? entry.service)?.trim() ?? '';
  return target.isEmpty ? null : target;
}

/// Coordinates browser-based signed-session verification for the download
/// queue (see rust_backend/crates/extensions/src/signed_session/exchange.rs for the flow): opens the
/// challenge for newly-failed items, keeps one challenge per extension at a
/// time, unblocks abandoned challenges after [timeout], and re-enqueues the
/// affected downloads once a grant arrives — mirroring upstream SpotiFLAC's
/// _handleVerificationRequiredDownload/_openVerificationAndWait.
class ExtensionVerificationCoordinator {
  ExtensionVerificationCoordinator({
    required this.openVerification,
    required this.retryItem,
    this.timeout = const Duration(minutes: 5),
  });

  /// Opens the pending browser challenge and says what came of it.
  final Future<VerificationOpening> Function(String extensionId)
      openVerification;

  /// Re-enqueues a failed queue item by its id.
  final void Function(String itemId) retryItem;

  /// How long an opened challenge blocks re-opening while no grant arrives
  /// (matches the server-side challenge expiry).
  final Duration timeout;

  final Map<String, Timer> _pendingByExtension = {};

  // Sources waiting for a page that another source owns: the grant arrives
  // under the owner's name.
  final Map<String, String> _ownerByExtension = {};

  List<DownloadEntry> _entries = const [];

  // '<trackId>::<extensionId>' pairs already auto-retried once. A retried
  // item that fails verification again is left failed instead of looping
  // browser → grant → retry forever (upstream's _verificationRetriedItemIds).
  final Set<String> _autoRetried = {};

  /// Watches queue transitions; a newly-failed verification error opens the
  /// challenge for its extension unless one is already pending.
  void onQueueChanged(List<DownloadEntry>? previous, List<DownloadEntry> next) {
    _entries = next;
    final previousById = {
      for (final e in previous ?? const <DownloadEntry>[]) e.itemId: e
    };
    for (final entry in next) {
      // A completed download re-arms the once-per-session guard for its track,
      // so a later session expiry can verify + auto-retry the same track again.
      // Safe against loops: success never re-triggers verification, and a
      // download stuck in a failing verify loop never reaches 'done'.
      if (entry.status == 'done' &&
          previousById[entry.itemId]?.status != 'done') {
        _autoRetried.removeWhere((key) => key.startsWith('${entry.track.id}::'));
        continue;
      }
      if (entry.status != 'failed') continue;
      if (previousById[entry.itemId]?.status == 'failed') continue;
      final target = verificationTargetFor(entry);
      if (target == null) continue;
      if (_pendingByExtension.containsKey(target)) continue;
      _pendingByExtension[target] =
          Timer(timeout, () => _pendingByExtension.remove(target));
      unawaited(_open(target));
    }
  }

  /// Handles a completed spotiflac://session-grant exchange. On success,
  /// re-enqueues the failed items waiting on [extensionId] (once per track).
  ///
  /// Only the items that failed *for this extension's verification* are retried
  /// — mirroring upstream SpotiFLAC's _handleVerificationRequiredDownload.
  /// Retrying every failed item (0.5.5) re-fired the whole album at once, which
  /// hammered the shared API into HTTP 429; rate-limit backoff now handles the
  /// transient failures instead.
  void onGrantCompleted(
    String extensionId,
    bool success,
    List<DownloadEntry> entries,
  ) {
    final waiting = {
      extensionId,
      for (final MapEntry(:key, :value) in _ownerByExtension.entries)
        if (value == extensionId) key,
    };
    for (final id in waiting) {
      _clearPending(id);
      if (success) _retryWaitingFor(id, entries);
    }
  }

  void _retryWaitingFor(String extensionId, List<DownloadEntry> entries) {
    for (final entry in entries) {
      if (entry.status != 'failed') continue;
      if (verificationTargetFor(entry) != extensionId) continue;
      if (!_autoRetried.add('${entry.track.id}::$extensionId')) continue;
      retryItem(entry.itemId);
    }
  }

  void dispose() {
    for (final timer in _pendingByExtension.values) {
      timer.cancel();
    }
    _pendingByExtension.clear();
    _ownerByExtension.clear();
  }

  Future<void> _open(String extensionId) async {
    var result = const VerificationOpening();
    try {
      result = await openVerification(extensionId);
    } finally {
      final owner = result.owner;
      if (!result.opened) {
        _clearPending(extensionId);
      } else if (owner != null && _pendingByExtension.containsKey(extensionId)) {
        _ownerByExtension[extensionId] = owner;
      }
    }
    if (result.alreadyVerified) _retryWaitingFor(extensionId, _entries);
  }

  void _clearPending(String extensionId) {
    _pendingByExtension.remove(extensionId)?.cancel();
    _ownerByExtension.remove(extensionId);
  }
}
