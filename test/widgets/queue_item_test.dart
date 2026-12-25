
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/download_progress.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/download_dir_provider.dart';
import 'package:lossless_music_download/providers/download_options_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/util/queue_view.dart';
import 'package:lossless_music_download/widgets/queue_item.dart';

class _Queue extends DownloadQueueController {
  final String path;
  String? downloadedAnyway;
  String? retried;
  String? cancelled;
  _Queue(this.path);
  @override
  void downloadAnyway(String itemId) {
    downloadedAnyway = itemId;
  }

  @override
  void retry(String itemId) => retried = itemId;

  @override
  void cancel(String itemId) => cancelled = itemId;

  @override
  List<DownloadEntry> build() => [
    DownloadEntry(
      track: const Track(id: 'tid1', name: 'My Song', artists: 'Artist Name'),
      itemId: 'existing',
      status: 'done',
      progress: 1,
      bytesReceived: 0,
      filePath: path,
      alreadyInLibrary: true,
      quality: 'FLAC',
    ),
  ];
}

// ---------------------------------------------------------------------------
// Minimal fake BackendBridge for queue item tests
// ---------------------------------------------------------------------------
class _FakeBridge extends BackendBridge {
  final List<String> cancelCalls = [];

  @override
  Future<void> cancelDownload(String itemId) async {
    cancelCalls.add(itemId);
  }

  @override
  Future<List<DownloadProgress>> getAllProgress() async => [];

  // Required: override initExtensionSystem and loadExtensionsFromDir
  // to avoid MethodChannel calls during test.
  @override
  Future<void> setExtensionStorageMasterKey(String masterKey) async {}

  @override
  Future<void> initExtensionSystem(String extDir, String dataDir) async {}

  @override
  Future<String?> loadExtensionsFromDir(String dirPath) async => null;

  @override
  Future<List<InstalledExtension>> getInstalledExtensions() async => [];
}

// ---------------------------------------------------------------------------
// Helper: pump a QueueItem inside the required widget tree
// ---------------------------------------------------------------------------
Future<void> _pumpView(
  WidgetTester tester,
  QueueItemView view,
  _FakeBridge bridge, {
  Locale locale = const Locale('en'),
  String existingPath = '/old/My Song.flac',
  _Queue? queue,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        backendBridgeProvider.overrideWithValue(bridge),
        downloadDirProvider.overrideWith((ref) async => '/downloads'),
        downloadQueueProvider.overrideWith(() => queue ?? _Queue(existingPath)),
        appDirsProvider.overrideWithValue(
          Future.value(('/fake/ext', '/fake/data')),
        ),
      ],
      child: MaterialApp(
        theme: appTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        home: Scaffold(
          body: QueueItem(view: view),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Single-pump variant for states with an indefinite animation (the finalizing
/// spinner never settles, so pumpAndSettle would time out).
Future<void> _pumpViewOnce(
  WidgetTester tester,
  QueueItemView view,
  _FakeBridge bridge,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        backendBridgeProvider.overrideWithValue(bridge),
        appDirsProvider.overrideWithValue(
          Future.value(('/fake/ext', '/fake/data')),
        ),
      ],
      child: MaterialApp(
        theme: appTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(body: QueueItem(view: view)),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  const track = Track(id: 'tid1', name: 'My Song', artists: 'Artist Name');

  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('QueueItem', () {
    testWidgets('done replacement shows CD replacement note', (tester) async {
      await _pumpView(tester, const QueueItemView(
        progress: DownloadProgress(itemId: 'replacement', status: 'done',
          progress: 1, bytesReceived: 100),
        track: track, replacedFakeHiRes: true,
      ), _FakeBridge());
      expect(find.text('Replaced fake Hi-Res with CD quality'), findsOneWidget);
    });
    testWidgets('same resolved destination hides Download anyway', (
      tester,
    ) async {
      await _pumpView(
        tester,
        const QueueItemView(
          progress: DownloadProgress(
            itemId: 'existing',
            status: 'done',
            progress: 1,
            bytesReceived: 0,
          ),
          track: track,
          alreadyInLibrary: true,
        ),
        _FakeBridge(),
        existingPath: '/downloads/Artist Name/My Song.flac',
      );
      expect(find.byTooltip('Download anyway'), findsNothing);
    });
    testWidgets('action updates when the current filename template changes', (
      tester,
    ) async {
      await _pumpView(
        tester,
        const QueueItemView(
          progress: DownloadProgress(
            itemId: 'existing',
            status: 'done',
            progress: 1,
            bytesReceived: 0,
          ),
          track: track,
          alreadyInLibrary: true,
        ),
        _FakeBridge(),
        existingPath: '/downloads/Artist Name/My Song.flac',
      );
      final container = ProviderScope.containerOf(
        tester.element(find.byType(QueueItem)),
      );
      expect(find.byTooltip('Download anyway'), findsNothing);
      await container
          .read(filenameTemplateProvider.notifier)
          .set('{title} new');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Download anyway'), findsOneWidget);
      await container.read(filenameTemplateProvider.notifier).set('{title}');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Download anyway'), findsNothing);
    });

    for (final same in [true, false]) {
      testWidgets(
        'current folder template and quality ${same ? "hide" : "show"} action',
        (tester) async {
          SharedPreferences.setMockInitialValues({
            'folder_organization': 'none',
            'album_folder_template': 'Custom/{quality}',
            'filename_template': '{artist} - {title} [{quality}]',
          });
          await _pumpView(
            tester,
            const QueueItemView(
              progress: DownloadProgress(
                itemId: 'existing',
                status: 'done',
                progress: 1,
                bytesReceived: 0,
              ),
              track: track,
              alreadyInLibrary: true,
            ),
            _FakeBridge(),
            existingPath: same
                ? '/downloads/Custom/FLAC/Artist Name - My Song [FLAC].flac'
                : '/downloads/Custom/MP3/Artist Name - My Song [MP3].flac',
          );
          expect(
            find.byTooltip('Download anyway'),
            same ? findsNothing : findsOneWidget,
          );
        },
      );
    }

    testWidgets('library duplicate offers Download anyway', (tester) async {
      final queue = _Queue('/old/My Song.flac');
      await _pumpView(
        tester,
        const QueueItemView(
          progress: DownloadProgress(
            itemId: 'existing',
            status: 'done',
            progress: 1,
            bytesReceived: 0,
          ),
          track: track,
          alreadyInLibrary: true,
        ),
        _FakeBridge(),
        queue: queue,
      );
      expect(find.byTooltip('Download anyway'), findsOneWidget);
      await tester.tap(find.byTooltip('Download anyway'));
      expect(queue.downloadedAnyway, 'existing');
    });

    testWidgets('library duplicate offers localized Vietnamese action', (
      tester,
    ) async {
      await _pumpView(
        tester,
        const QueueItemView(
          progress: DownloadProgress(
            itemId: 'existing',
            status: 'done',
            progress: 1,
            bytesReceived: 0,
          ),
          track: track,
          alreadyInLibrary: true,
        ),
        _FakeBridge(),
        locale: const Locale('vi'),
      );
      expect(find.byTooltip('Tải lại'), findsOneWidget);
    });


    testWidgets('track name shows (not itemId) when track is provided',
        (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'dl_abc_tid1',
          status: 'downloading',
          progress: 0.6,
          bytesReceived: 196083712,
        ),
        track: track,
      );

      await _pumpView(tester, view, bridge);

      // Track name must appear
      expect(find.text('My Song'), findsOneWidget);
      // itemId must NOT appear as title
      expect(find.text('dl_abc_tid1'), findsNothing);
    });

    testWidgets('downloading item shows MB in status line and cancel icon',
        (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'track-abc-123',
          status: 'downloading',
          progress: 0.6,
          bytesReceived: 196083712,
        ),
        track: track,
        totalBytes: 327155712,
        speedBytesPerSec: 11953766.0,
        eta: const Duration(seconds: 11),
      );

      await _pumpView(tester, view, bridge);

      // mono status line contains 'MB/s' or 'KB/s'
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              (w.data?.contains('MB/s') == true ||
                  w.data?.contains('KB/s') == true),
        ),
        findsWidgets,
      );

      // cancel icon present
      expect(find.byIcon(Icons.cancel_outlined), findsOneWidget);
    });

    testWidgets('downloading item cancel icon goes through the queue',
        (tester) async {
      final bridge = _FakeBridge();
      final queue = _Queue('/old/My Song.flac');
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'track-abc-123',
          status: 'downloading',
          progress: 0.6,
          bytesReceived: 196083712,
        ),
        track: track,
      );

      await _pumpView(tester, view, bridge, queue: queue);

      await tester.tap(find.byIcon(Icons.cancel_outlined));
      await tester.pumpAndSettle();

      expect(queue.cancelled, 'track-abc-123');
    });

    for (final (locale, text) in [
      ('en', 'Cancelled · tap to download again'),
      ('vi', 'Đã huỷ · chạm để tải lại'),
    ]) {
      testWidgets('cancelled item is not shown as an error ($locale)',
          (tester) async {
        final queue = _Queue('/old/My Song.flac');
        await _pumpView(
          tester,
          const QueueItemView(
            progress: DownloadProgress(
              itemId: 'track-cancelled',
              status: 'cancelled',
              progress: 0.3,
              bytesReceived: 10,
            ),
            track: track,
            error: 'download cancelled',
          ),
          _FakeBridge(),
          locale: Locale(locale),
          queue: queue,
        );
        expect(find.text(text), findsOneWidget);
        expect(find.textContaining('download cancelled'), findsNothing);
        await tester.tap(find.byIcon(Icons.refresh));
        expect(queue.retried, 'track-cancelled');
      });
    }

    testWidgets('failed item shows failed status text', (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'track-fail-456',
          status: 'failed',
          progress: 0.0,
          bytesReceived: 0,
        ),
        track: track,
      );

      await _pumpView(tester, view, bridge);

      // Should show the failed l10n text "Failed · tap to retry"
      expect(find.textContaining('retry'), findsOneWidget);
    });

    testWidgets('done item shows done/check icon', (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'track-done-789',
          status: 'completed',
          progress: 1.0,
          bytesReceived: 327155712,
        ),
        track: track,
      );

      await _pumpView(tester, view, bridge);

      // check_circle or verified icon present
      expect(
        find.byWidgetPredicate((w) =>
            w is Icon &&
            (w.icon == Icons.check_circle_outline ||
                w.icon == Icons.verified_outlined ||
                w.icon == Icons.check_circle ||
                w.icon == Icons.verified)),
        findsOneWidget,
      );
    });

    testWidgets('finalizing (metadata) item shows finalizing text + spinner',
        (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'track-finalizing-1',
          status: 'metadata',
          progress: 1.0,
          bytesReceived: 327155712,
        ),
        track: track,
      );

      await _pumpViewOnce(tester, view, bridge);

      expect(find.textContaining('metadata'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('queued item shows queued text', (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'track-queued-000',
          status: 'queued',
          progress: 0.0,
          bytesReceived: 0,
        ),
      );

      await _pumpView(tester, view, bridge);

      // Should show "In queue" from l10n
      expect(find.textContaining('queue'), findsWidgets);
    });

    testWidgets('itemId shown as fallback title when track is null',
        (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'dl_no_track_xyz',
          status: 'downloading',
          progress: 0.3,
          bytesReceived: 50000,
        ),
      );

      await _pumpView(tester, view, bridge);

      // itemId shown when no track
      expect(find.text('dl_no_track_xyz'), findsOneWidget);
    });

    testWidgets('done item with fallback shows winning provider + fallback note',
        (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'track-fallback-1',
          status: 'completed',
          progress: 1.0,
          bytesReceived: 327155712,
        ),
        track: track,
        service: 'amazon',
        resolvedService: 'qobuz',
      );

      await _pumpView(tester, view, bridge);

      expect(find.textContaining('qobuz'), findsOneWidget);
      expect(find.textContaining('fallback'), findsOneWidget);
    });

    testWidgets('done item without fallback shows plain provider line only',
        (tester) async {
      final bridge = _FakeBridge();
      final view = QueueItemView(
        progress: const DownloadProgress(
          itemId: 'track-noFallback-1',
          status: 'completed',
          progress: 1.0,
          bytesReceived: 327155712,
        ),
        track: track,
        service: 'qobuz',
        resolvedService: 'qobuz',
      );

      await _pumpView(tester, view, bridge);

      expect(find.textContaining('qobuz'), findsOneWidget);
      expect(find.textContaining('fallback'), findsNothing);
    });
  });
}
