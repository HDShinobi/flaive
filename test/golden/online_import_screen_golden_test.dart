import 'package:alchemist/alchemist.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lossless_music_download/l10n/app_localizations.dart';
import 'package:lossless_music_download/models/track.dart';
import 'package:lossless_music_download/providers/download_queue_provider.dart';
import 'package:lossless_music_download/providers/online_import_provider.dart';
import 'package:lossless_music_download/screens/online_import_screen.dart';
import 'package:lossless_music_download/theme/app_theme.dart';

class _Import extends OnlineImportNotifier {
  _Import(this.result);
  final OnlineImport? result;
  @override
  OnlineImport? build() => result;
}

class _Queue extends DownloadQueueController {
  @override
  List<DownloadEntry> build() => const [];
}

Widget _wrap(OnlineImport? result) => ProviderScope(
      overrides: [
        onlineImportProvider.overrideWith(() => _Import(result)),
        downloadQueueProvider.overrideWith(_Queue.new),
      ],
      child: MaterialApp(
        theme: appTheme(),
        locale: const Locale('vi'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: const OnlineImportScreen(),
      ),
    );

void main() {
  goldenTest(
    'OnlineImportScreen renders',
    fileName: 'online_import_screen',
    builder: () => GoldenTestGroup(
      children: [
        for (final (name, result) in [
          ('empty', null),
          (
            'songs',
            OnlineImport(title: 'Album X', skipped: 2, tracks: [
              for (final (i, song) in ['Mở đầu', 'Bài thứ hai', 'Kết'].indexed)
                Track(
                  id: 'import-$i',
                  name: song,
                  artists: i == 1 ? 'Ca sĩ' : '',
                  albumName: 'Album X',
                  audioQuality: 'FLAC',
                  previewUrl: 'http://127.0.0.1/$i',
                  importSource: const {
                    'file': {'type': 'transferit', 'size': 32505856},
                  },
                ),
            ]),
          ),
          (
            'albums',
            const OnlineImport(title: 'Tuyển tập', tracks: [], archives: [
              ImportAlbum(id: 'a', title: 'Đĩa một', tracks: [
                Track(id: '1', name: 'Khúc đêm', artists: 'Jay Chou', albumName: 'Đĩa một',
                    audioQuality: 'FLAC', previewUrl: 'http://127.0.0.1/1',
                    importSource: {'file': {'size': 47500000}}),
                Track(id: '2', name: 'Bão xanh', artists: 'Jay Chou', albumName: 'Đĩa một',
                    audioQuality: 'FLAC', previewUrl: 'http://127.0.0.1/2',
                    importSource: {'file': {'size': 62400000}}),
              ]),
              ImportAlbum(id: 'b', title: 'Đĩa hai', error: OnlineImportFailure('quota')),
              ImportAlbum(id: 'c', title: 'Đĩa ba', error: OnlineImportFailure('locked')),
            ]),
          ),
        ])
          GoldenTestScenario(
            name: name,
            constraints: const BoxConstraints.tightFor(width: 390, height: 844),
            child: _wrap(result),
          ),
      ],
    ),
  );
}
