import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/services/ffmpeg_metadata_service.dart';
import 'package:lossless_music_download/vendor/spotiflac/convert_service.dart';

void main() {
  test('Opus conversion writes the source cover as an audio comment', () async {
    final root = Directory('${Directory.systemTemp.path}/codex-scratch');
    await root.create(recursive: true);
    final dir = await root.createTemp('opus-conversion-');
    final input = '${dir.path}/source.flac';
    final picture = [0xff, 0xd8, 0xff, 0xdb];
    const channel = MethodChannel('plugins.flutter.io/path_provider');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final originalProbe = FfmpegMetadataService.opusHasCover;
    final originalExec = FfmpegMetadataService.execRunner;
    final originalConvert = ConvertService.runner;
    addTearDown(() async {
      messenger.setMockMethodCallHandler(channel, null);
      FfmpegMetadataService.opusHasCover = originalProbe;
      FfmpegMetadataService.execRunner = originalExec;
      ConvertService.runner = originalConvert;
      await dir.delete(recursive: true);
    });
    messenger.setMockMethodCallHandler(channel, (_) async => dir.path);
    FfmpegMetadataService.opusHasCover = (path) async => path == input;
    FfmpegMetadataService.execRunner = (args) async {
      expect(args, containsAllInOrder(['-i', input, '-map', '0:v:0']));
      await File(args.last).writeAsBytes(picture);
      return true;
    };
    ConvertService.runner = (args) async {
      expect(args, containsAllInOrder(['-map', '0:a']));
      expect(args, isNot(contains('0:v?')));
      final comment = args[args.indexOf('-metadata:s:a') + 1];
      expect(comment, startsWith('METADATA_BLOCK_PICTURE='));
      final block = base64Decode(comment.substring('METADATA_BLOCK_PICTURE='.length));
      expect(block.sublist(block.length - picture.length), picture);
      return true;
    };
    expect(await ConvertService.convert(inputPath: input, format: 'opus', bitrate: '192k'),
        '${dir.path}/source.opus');
  });

  group('convertOutputExtension', () {
    test('maps each format to its container extension', () {
      expect(convertOutputExtension('mp3'), '.mp3');
      expect(convertOutputExtension('opus'), '.opus');
      expect(convertOutputExtension('aac'), '.m4a');
      expect(convertOutputExtension('flac'), '.flac');
      expect(convertOutputExtension('wav'), '.wav');
    });

    test('is case-insensitive and returns null for unsupported', () {
      expect(convertOutputExtension('MP3'), '.mp3');
      expect(convertOutputExtension('ogg'), isNull);
    });
  });

  group('convertOutputPath', () {
    test('swaps the extension on the input path', () {
      expect(
        convertOutputPath('/music/Song.flac', 'mp3'),
        '/music/Song.mp3',
      );
      expect(
        convertOutputPath('/a/b/Track Name.flac', 'aac'),
        '/a/b/Track Name.m4a',
      );
    });
  });

  group('buildConvertArgs', () {
    for (final format in ['flac', 'mp3', 'aac']) {
      test('$format carries attached artwork', () {
        expect(buildConvertArgs(input: 'in', output: 'out', format: format,
          bitrate: '320k'), containsAllInOrder([
          '-map', '0:v?', '-c:v', 'copy', '-disposition:v', 'attached_pic',
        ]));
      });
    }

    test('lossy targets carry the bitrate flag', () {
      final mp3 = buildConvertArgs(
          input: '/in.flac', output: '/out.mp3', format: 'mp3', bitrate: '320k');
      expect(mp3, contains('libmp3lame'));
      expect(mp3, containsAllInOrder(['-b:a', '320k']));
      expect(mp3, containsAllInOrder(['-i', '/in.flac']));
      expect(mp3, containsAllInOrder(['/out.mp3', '-y']));

      final opus = buildConvertArgs(
          input: '/in.flac', output: '/out.opus', format: 'opus', bitrate: '256k');
      expect(opus, contains('libopus'));
      expect(opus, isNot(contains('0:v?')));
      expect(opus, containsAllInOrder(['-b:a', '256k']));

      final aac = buildConvertArgs(
          input: '/in.flac', output: '/out.m4a', format: 'aac', bitrate: '256k');
      expect(aac, contains('aac'));
      expect(aac, containsAllInOrder(['-b:a', '256k']));
    });

    test('lossless targets (flac/wav) omit the bitrate flag', () {
      final flac = buildConvertArgs(
          input: '/in.wav', output: '/out.flac', format: 'flac', bitrate: '320k');
      expect(flac, contains('flac'));
      expect(flac, isNot(contains('-b:a')));

      final wav = buildConvertArgs(
          input: '/in.flac', output: '/out.wav', format: 'wav', bitrate: '320k');
      expect(wav, contains('pcm_s16le'));
      expect(wav, isNot(contains('-b:a')));
    });

    test('always overwrites output (-y) and copies metadata', () {
      final args = buildConvertArgs(
          input: '/in.flac', output: '/out.mp3', format: 'mp3', bitrate: '320k');
      expect(args, contains('-y'));
      expect(args, containsAllInOrder(['-map', '0:a']));
      expect(args, containsAllInOrder(['-map_metadata', '0']));
    });
  });
}
