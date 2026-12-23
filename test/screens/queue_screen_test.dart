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

class _Sources extends ExtensionsController {
  @override
  Future<List<InstalledExtension>> build() async => [
    InstalledExtension.fromJson({'id': 'qobuz', 'name': 'Qobuz Studio'}),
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
