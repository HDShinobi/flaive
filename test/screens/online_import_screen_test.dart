import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/installed_extension.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/extensions_provider.dart';
import 'package:lossless_music_download/screens/online_import_screen.dart';
import 'package:lossless_music_download/services/backend_bridge.dart';
import 'package:lossless_music_download/theme/app_theme.dart';
import 'package:lossless_music_download/widgets/preview_button.dart';

class _Bridge extends BackendBridge {
  _Bridge(this.answers);
  final Map<String, Map<String, dynamic>> answers;
  final handled = <String>[];

  @override
  Future<Map<String, dynamic>> resolveImport(String input) async =>
      answers[input]!;

  @override
  Future<Map<String, dynamic>?> handleUrl(String url) async {
    handled.add(url);
    return {
      'type': 'album',
      'name': 'Tape',
      'extension_id': 'archive-org',
      'tracks': [
        {'id': 'tape/a.flac', 'name': 'Live Song', 'artists': 'Band'},
      ],
    };
  }
}

class _Queue extends DownloadQueueController {
  final added = <Track>[];
  bool? bypassed;

  @override
  List<DownloadEntry> build() => const [];

  @override
  Future<({int added, int downloaded, int queued})> enqueueBatch(
    Iterable<Track> tracks, {
    String? service,
    String? quality,
    String? playlistName,
    bool bypassDuplicateCheck = false,
  }) async {
    added.addAll(tracks);
    bypassed = bypassDuplicateCheck;
    return (added: tracks.length, downloaded: 0, queued: 0);
  }
}

class _Extensions extends ExtensionsController {
  _Extensions(this.list);
  final List<InstalledExtension> list;
  @override
  Future<List<InstalledExtension>> build() async => list;
}

const _archive = InstalledExtension(
  id: 'archive-org', name: 'archive-org', displayName: 'Archive.org',
  version: '1.0.0', description: '', status: 'active', enabled: true,
  types: ['download'], permissions: [], hasMetadataProvider: true,
  hasDownloadProvider: true, hasLyricsProvider: false,
  qualityOptions: [
    ExtensionQualityOption(id: 'LOSSLESS', label: 'Lossless', description: ''),
    ExtensionQualityOption(id: 'HIGH', label: 'High', description: ''),
    ExtensionQualityOption(id: 'LIGHT', label: 'Light', description: ''),
  ],
);

Map<String, dynamic> _song(int n) => {
  'id': 'import-$n',
  'name': 'Bài $n',
  'artists': '',
  'album_name': 'Album X',
  'audio_quality': 'FLAC',
  'preview_url': 'http://127.0.0.1:1/x/$n.flac',
  'import_source': {
    'path': 'Album X/0$n.flac',
    'file': {
      'type': 'drive', 'id': 'f',
      'zip': {'offset': n, 'size': 31457280},
    },
  },
};

void main() {
  Future<(_Bridge, _Queue)> pump(
    WidgetTester tester,
    Map<String, Map<String, dynamic>> answers, {
    String? input,
    List<InstalledExtension> extensions = const [],
  }) async {
    final bridge = _Bridge(answers);
    final queue = _Queue();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        backendBridgeProvider.overrideWithValue(bridge),
        downloadQueueProvider.overrideWith(() => queue),
        extensionsProvider.overrideWith(() => _Extensions(extensions)),
      ],
      child: MaterialApp(
        theme: appTheme(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('vi'),
        home: OnlineImportScreen(initialInput: input),
      ),
    ));
    await tester.pumpAndSettle();
    return (bridge, queue);
  }

  final album = {
    'title': 'Album X', 'skipped': 1, 'tracks': [_song(1), _song(2), _song(3)],
  };

  testWidgets('lists songs with format, size and play buttons', (tester) async {
    final (_, queue) = await pump(tester, {'1234-5678': album}, input: '1234-5678');
    expect(find.text('3 bài'), findsOneWidget);
    expect(find.text('1 mục không đọc được'), findsOneWidget);
    expect(find.text('FLAC · 30.0 MB'), findsNWidgets(3));
    expect(find.byType(PreviewButton), findsNWidgets(3));

    await tester.tap(find.text('Tải tất cả'));
    await tester.pump();
    expect(queue.added.map((e) => e.id), ['import-1', 'import-2', 'import-3']);
    expect(queue.bypassed, isTrue);
    expect(queue.added.first.importSource!['path'], 'Album X/01.flac');
  });

  testWidgets('downloads only the selected songs', (tester) async {
    final (_, queue) = await pump(tester, {'1234-5678': album}, input: '1234-5678');
    await tester.longPress(find.text('Bài 1'));
    await tester.pump();
    await tester.tap(find.text('Bài 3'));
    await tester.pump();
    await tester.tap(find.byTooltip('Tải xuống'));
    await tester.pump();
    expect(queue.added.map((e) => e.name), ['Bài 1', 'Bài 3']);
  });

  testWidgets('explains a failure, then opens another link', (tester) async {
    await pump(tester, {
      'https://drive.google.com/file/d/x/view': {'error_code': 'quota', 'error': 'raw'},
      '1111-2222': album,
    }, input: 'https://drive.google.com/file/d/x/view');
    expect(find.text('File này đã hết lượt tải. Hãy thử lại sau.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1111-2222');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();
    expect(find.text('Bài 2'), findsOneWidget);
  });

  testWidgets('hands Archive.org links to its source', (tester) async {
    final answers = {
      'https://archive.org/details/tape': {'forward_url': 'https://archive.org/details/tape'},
    };
    await pump(tester, answers, input: answers.keys.first);
    expect(find.textContaining('Hãy cài nguồn Archive.org'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    final (bridge, queue) = await pump(tester, answers,
        input: answers.keys.first, extensions: const [_archive]);
    expect(bridge.handled, ['https://archive.org/details/tape']);
    await tester.tap(find.text('Tải tất cả'));
    await tester.pumpAndSettle();
    expect(queue.added, isEmpty); // asks for a quality first
    expect(find.text('Archive.org'), findsOneWidget);
    for (final label in ['Lossless', 'Cao', 'Nhẹ']) {
      expect(find.text(label), findsOneWidget);
    }
  });
}
