import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/downloads_provider.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/screens/queue_screen.dart';
import 'package:lossless_music_download/theme/app_theme.dart';

class _EmptyQueue extends DownloadQueueController {
  @override
  List<DownloadEntry> build() => [];
}

class _FailedQueue extends DownloadQueueController {
  @override
  List<DownloadEntry> build() => [
    for (final (id, count, type, message) in [
      ('one', 1, 'not_found', 'No match'),
      ('three', 3, 'not_found', 'No match'),
      ('network', 1, 'network', 'Connection failed'),
      ('length', 2, 'not_found',
          'All providers failed. qobuz reported Audio duration mismatch: '
          'expected 200s, received 30s'),
      ('busy', 1, 'server_busy', 'SERVER_BUSY'),
      ('clock', 1, 'clock_skew', 'CLOCK_SKEW'),
      ('limited', 1, 'rate_limited', 'GATEWAY_RATE_LIMITED'),
      ('pending', 1, 'transfer_pending', 'TRANSFER_PENDING'),
    ])
      DownloadEntry(
        track: Track(id: id, name: 'Song $id', artists: 'Artist'),
        itemId: id,
        status: 'failed',
        progress: 0,
        bytesReceived: 0,
        error: message,
        errorType: type,
        providersTried: count,
        service: 'requested',
        verificationService: 'qobuz',
      ),
  ];
}

class _ArchiveQueue extends DownloadQueueController {
  @override
  List<DownloadEntry> build() => [
    DownloadEntry(
      track: const Track(id: 'a/1.mp3', name: 'Locked', artists: 'Artist', audioQuality: 'MP3 184k'),
      itemId: 'locked', status: 'failed', progress: 0, bytesReceived: 0,
      error: 'Fallback stopped by archive-org: Archive.org allows streaming only for this item',
      errorType: 'not_available', providersTried: 1, service: kArchiveExtensionId,
    ),
    DownloadEntry(
      track: const Track(id: 'b/1.flac', name: 'Light', artists: 'Artist', audioQuality: 'FLAC'),
      itemId: 'light', status: 'done', progress: 1, bytesReceived: 1,
      service: kArchiveExtensionId, resolvedService: kArchiveExtensionId, filePath: '/m/01. Light.ogg',
    ),
  ];
}

class _Sources extends ExtensionsController {
  @override
  Future<List<InstalledExtension>> build() async => [
    InstalledExtension.fromJson({'id': 'qobuz', 'name': 'Qobuz Studio'}),
    InstalledExtension.fromJson({'id': kArchiveExtensionId, 'name': 'Archive.org'}),
  ];
}

void main() {
  testWidgets('failed rows show the number of sources or the only source name', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadQueueProvider.overrideWith(_FailedQueue.new),
          downloadsProvider.overrideWith((ref) => Stream.value([])),
          extensionsProvider.overrideWith(_Sources.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: QueueScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Not found on Qobuz Studio'), findsOneWidget);
    expect(find.textContaining('Not found on 3 sources'), findsOneWidget);
    expect(find.textContaining('Connection failed · Tried Qobuz Studio'), findsOneWidget);
    expect(find.textContaining('expected 200s, received 30s · Tried 2 sources'), findsOneWidget);
  });

  testWidgets('failed rows put the server\'s refusals into words', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadQueueProvider.overrideWith(_FailedQueue.new),
          downloadsProvider.overrideWith((ref) => Stream.value([])),
          extensionsProvider.overrideWith(_Sources.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: QueueScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('server is busy'), findsOneWidget);
    expect(find.textContaining('date and time'), findsOneWidget);
    expect(find.textContaining('Too many requests'), findsOneWidget);
    expect(find.textContaining('still preparing'), findsOneWidget);
    for (final code in ['SERVER_BUSY', 'CLOCK_SKEW', 'RATE_LIMITED', 'TRANSFER_PENDING']) {
      expect(find.textContaining(code), findsNothing, reason: code);
    }
  });

  testWidgets('Archive.org rows explain stream-only songs and show the saved format', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadQueueProvider.overrideWith(_ArchiveQueue.new),
          downloadsProvider.overrideWith((ref) => Stream.value([])),
          extensionsProvider.overrideWith(_Sources.new),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: QueueScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('lets you play this song but not download it'), findsOneWidget);
    expect(find.textContaining('Fallback stopped'), findsNothing);
    expect(find.text('OGG'), findsOneWidget);
    expect(find.text('FLAC'), findsNothing);
    expect(find.text('Downloaded via Archive.org'), findsOneWidget);
  });

  testWidgets('empty queue disables pause and opens the Search branch', (
    tester,
  ) async {
    final router = GoRouter(
      initialLocation: '/queue',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (_, _, shell) => shell,
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(
                  path: '/search',
                  builder: (_, _) =>
                      const Scaffold(body: Text('Search destination')),
                ),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/queue', builder: (_, _) => const QueueScreen()),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          downloadQueueProvider.overrideWith(_EmptyQueue.new),
          downloadsProvider.overrideWith((_) => Stream.value([])),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          theme: appTheme(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Nothing downloading yet'), findsOneWidget);
    expect(
      tester
          .widget<IconButton>(find.widgetWithIcon(IconButton, Icons.pause))
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Search songs'));
    await tester.pumpAndSettle();
    expect(find.text('Search destination'), findsOneWidget);
  });
}
