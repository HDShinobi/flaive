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
  final opened = <String>[];

  @override
  Future<Map<String, dynamic>> openImportArchive(
    String path, Map<String, dynamic> file,
  ) async {
    opened.add(path);
    return _locked(path, file['password'] as String?) ?? answers[path]!;
  }

  @override
  Future<Map<String, dynamic>> resolveImport(
    String input, {
    String? password,
  }) async => _locked(input, password) ?? answers[input]!;

  /// The password of each locked link or archive.
  final passwords = <String, String>{};

  Map<String, dynamic>? _locked(String key, String? password) =>
      switch (passwords[key]) {
        null => null,
        final right when right == password => null,
        _ => {'error_code': password == null ? 'locked' : 'wrong_password'},
      };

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
    Map<String, String> passwords = const {},
  }) async {
    final bridge = _Bridge(answers)..passwords.addAll(passwords);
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

  Map<String, dynamic> folder(int count) => {
    'title': 'Tuyển tập', 'skipped': 0, 'tracks': [],
    'archives': [
      for (var i = 1; i <= count; i++)
        {
          'id': 'zip-$i', 'title': 'Đĩa $i', 'path': 'Tuyển tập/Đĩa $i.zip',
          'file': {'type': 'drive', 'id': 'f$i'},
        },
    ],
  };

  testWidgets('shows each archive as a section and downloads one', (tester) async {
    final (bridge, queue) = await pump(tester, {
      '1234-5678': folder(2),
      'Tuyển tập/Đĩa 1.zip': {'title': 'Đĩa 1', 'tracks': [_song(1), _song(2)]},
      'Tuyển tập/Đĩa 2.zip': {'error_code': 'quota', 'error': 'raw'},
    }, input: '1234-5678');
    expect(find.text('2 album'), findsOneWidget);
    expect(find.text('Bài 1'), findsOneWidget);
    expect(find.text('File này đã hết lượt tải. Hãy thử lại sau.'), findsOneWidget);
    expect(bridge.opened, hasLength(2)); // a failure is not repeated by itself

    await tester.tap(find.text('Đĩa 1'));
    await tester.pumpAndSettle();
    expect(find.text('Bài 1'), findsNothing);
    await tester.tap(find.text('Tải album'));
    await tester.pumpAndSettle();
    expect(queue.added.map((e) => e.id), ['import-1', 'import-2']);

    bridge.answers['Tuyển tập/Đĩa 2.zip'] = {'title': 'Đĩa 2', 'tracks': [_song(3)]};
    await tester.tap(find.byTooltip('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Bài 3'), findsOneWidget);
    expect(find.text('2 album · 3 bài'), findsOneWidget);
  });

  testWidgets('reads archives on screen only, and all of them to download all',
      (tester) async {
    final (bridge, queue) = await pump(tester, {
      '1234-5678': folder(30),
      for (var i = 1; i <= 30; i++)
        'Tuyển tập/Đĩa $i.zip': {
          'title': 'Đĩa $i', 'tracks': [_song(i * 10), _song(i * 10 + 1)],
        },
    }, input: '1234-5678');
    expect(bridge.opened.length, inInclusiveRange(1, 15));
    await tester.tap(find.text('Tải tất cả'));
    await tester.pumpAndSettle();
    expect(bridge.opened.toSet(), hasLength(30));
    expect(bridge.opened, hasLength(30));
    expect(queue.added, hasLength(60));
  });

  Future<void> enterPassword(WidgetTester tester, String password) async {
    await tester.enterText(find.widgetWithText(TextField, 'Mật khẩu giải nén'), password);
    await tester.tap(find.text('Mở'));
    await tester.pumpAndSettle();
  }

  testWidgets('asks for one password and tries it on the other albums', (tester) async {
    final (bridge, queue) = await pump(tester, {
      '1234-5678': folder(3),
      for (var i = 1; i <= 3; i++)
        'Tuyển tập/Đĩa $i.zip': {'title': 'Đĩa $i', 'tracks': [_song(i)]},
    }, input: '1234-5678', passwords: {
      'Tuyển tập/Đĩa 1.zip': 'đúng', 'Tuyển tập/Đĩa 2.zip': 'đúng',
      'Tuyển tập/Đĩa 3.zip': 'khác',
    });
    expect(find.text('Cần mật khẩu để mở.'), findsNWidgets(3));
    final reads = bridge.opened.length;
    await tester.tap(find.text('Tải tất cả'));
    await tester.pumpAndSettle();
    expect(bridge.opened, hasLength(reads), reason: 'no request without a password');

    await tester.tap(find.text('Nhập mật khẩu').first);
    await tester.pumpAndSettle();
    await enterPassword(tester, 'sai');
    expect(find.text('Sai mật khẩu.'), findsOneWidget);

    await tester.tap(find.text('Nhập mật khẩu').first);
    await tester.pumpAndSettle();
    await enterPassword(tester, 'đúng');
    expect(find.text('Bài 1'), findsOneWidget);
    expect(find.text('Bài 2'), findsOneWidget);
    expect(find.text('Cần mật khẩu để mở.'), findsOneWidget); // has its own
    await tester.tap(find.text('Tải album').first);
    await tester.pumpAndSettle();
    expect(queue.added.map((e) => e.id), ['import-1']);
  });

  testWidgets('asks for the password of a single archive', (tester) async {
    await pump(tester, {'1234-5678': album},
        input: '1234-5678', passwords: {'1234-5678': 'đúng'});
    await tester.tap(find.text('Nhập mật khẩu'));
    await tester.pumpAndSettle();
    await enterPassword(tester, 'sai');
    expect(find.text('Sai mật khẩu.'), findsOneWidget);
    await tester.tap(find.text('Nhập mật khẩu'));
    await tester.pumpAndSettle();
    await enterPassword(tester, 'đúng');
    expect(find.text('Bài 1'), findsOneWidget);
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
