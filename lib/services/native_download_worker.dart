import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A single item's state as reported by the native download worker snapshot.
class NativeWorkerItemState {
  final String itemId;
  final String status;
  final double progress;
  final int bytesReceived;
  final int bytesTotal;
  final String? error;
  final String? errorType;
  final int? providersTried;

  /// Seconds the backend asked us to wait before retrying a rate-limited
  /// (HTTP 429) item, from the download result's `retry_after_seconds`. 0 when
  /// absent. Lets the queue's backoff honor the server's Retry-After.
  final int retryAfterSeconds;

  /// Extension that raised a verification_required error, as reported by the
  /// backend download result's `service` field. Null for other failures.
  final String? service;

  /// Service resolved during download, as populated by the native worker.
  /// Reflects the actual service that was used for the download.
  final String? resolvedService;

  /// Final path after native container conversion and metadata finalization.
  final String? filePath;

  /// Engine success reused the destination instead of downloading a new file.
  final bool alreadyExists;
  final bool replacedFakeHiRes;

  const NativeWorkerItemState({
    required this.itemId,
    required this.status,
    required this.progress,
    required this.bytesReceived,
    required this.bytesTotal,
    this.error,
    this.errorType,
    this.providersTried,
    this.retryAfterSeconds = 0,
    this.service,
    this.resolvedService,
    this.filePath,
    this.alreadyExists = false,
    this.replacedFakeHiRes = false,
  });

  factory NativeWorkerItemState.fromJson(Map<String, dynamic> j) => NativeWorkerItemState(
        itemId: (j['item_id'] ?? '').toString(),
        status: (j['status'] ?? '').toString(),
        progress: (j['progress'] as num?)?.toDouble() ?? 0.0,
        bytesReceived: (j['bytes_received'] as num?)?.toInt() ?? 0,
        bytesTotal: (j['bytes_total'] as num?)?.toInt() ?? 0,
        error: j['error']?.toString(),
        errorType: j['error_type']?.toString(),
        providersTried: (j['providers_tried'] as num?)?.toInt(),
        retryAfterSeconds: (j['retry_after_seconds'] as num?)?.toInt() ?? 0,
        service: j['service']?.toString(),
        resolvedService: j['resolved_service']?.toString(),
        filePath: j['file_path']?.toString(),
        alreadyExists: j['already_exists'] == true,
        replacedFakeHiRes: j['replaced_fake_hires'] == true,
      );
}

/// The full state of an in-progress (or just-finished) native worker run.
class NativeWorkerSnapshot {
  final String runId;
  final bool isRunning;
  final bool isPaused;
  final String? pauseReason;
  final List<NativeWorkerItemState> items;

  const NativeWorkerSnapshot({
    required this.runId,
    required this.isRunning,
    this.isPaused = false,
    this.pauseReason,
    required this.items,
  });

  factory NativeWorkerSnapshot.fromJson(Map<String, dynamic> j) => NativeWorkerSnapshot(
        runId: (j['run_id'] ?? '').toString(),
        isRunning: j['is_running'] == true,
        isPaused: j['is_paused'] == true,
        pauseReason: j['pause_reason']?.toString(),
        items: (j['items'] as List? ?? const [])
            .map((e) => NativeWorkerItemState.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

/// Wraps a single item's identity + its already-built [DownloadRequest] JSON
/// into the envelope the native worker expects.
Map<String, dynamic> buildNativeWorkerRequest({
  required String itemId,
  required String trackName,
  required String artistName,
  required Map<String, dynamic> requestJson,
}) {
  return {
    'contract_version': 1,
    'item_id': itemId,
    'track_name': trackName,
    'artist_name': artistName,
    'request_json': jsonEncode(requestJson),
  };
}

/// Thin wrapper over the native (Kotlin) background download worker.
/// Only meaningful on Android; [isAvailable] is false everywhere else so
/// callers fall back to the existing Dart-only download path.
class NativeDownloadWorker {
  NativeDownloadWorker([MethodChannel? channel])
      : _c = channel ?? const MethodChannel('xyz.losslessmusic/native');
  final MethodChannel _c;

  bool get isAvailable => Platform.isAndroid;

  Future<void> start(List<Map<String, dynamic>> requests, {required String runId, Map<String, dynamic> settings = const {}}) {
    return _c.invokeMethod('startNativeDownloadWorker', {
      'requestsJson': jsonEncode(requests),
      'settingsJson': jsonEncode({...settings, 'run_id': runId}),
    });
  }

  Future<NativeWorkerSnapshot?> getSnapshot() async {
    final raw = await _c.invokeMethod<String>('getNativeDownloadWorkerSnapshot');
    if (raw == null || raw.isEmpty) return null;
    return NativeWorkerSnapshot.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
  }

  Future<void> cancelItem(String itemId) =>
      _c.invokeMethod('cancelNativeDownloadWorkerItem', {'itemId': itemId});

  Future<void> pause() => _c.invokeMethod('pauseNativeDownloadWorker');
  Future<void> resume() => _c.invokeMethod('resumeNativeDownloadWorker');

  Future<bool> isNetworkAllowed() async => !Platform.isAndroid ||
      await _c.invokeMethod<bool>('isDownloadNetworkAllowed') == true;

  Future<void> stop() => _c.invokeMethod('stopNativeDownloadWorker');
}

/// Fallback execution still uses Android's active-network policy, not reachability
/// guesses. Polling also recovers from a missed platform callback.
final downloadNetworkAllowedProvider = FutureProvider<bool>((ref) async {
  try { return await NativeDownloadWorker().isNetworkAllowed(); }
  catch (_) { return false; }
});
