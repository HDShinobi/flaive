import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/utils/import_link.dart';

void main() {
  test('recognises import links and codes, and leaves searches alone', () {
    for (final input in [
      'https://drive.google.com/file/d/abc/view',
      'Album: https://drive.google.com/drive/folders/abc nhé',
      'https://transfer.it/t/dFc9CDghxLaS',
      'https://downcode.org/?code=1234-5678',
      ' 1234-5678 ',
    ]) {
      expect(isImportInput(input), isTrue, reason: input);
    }
    for (final input in [
      '12345678',
      '1989 taylor swift',
      'https://open.spotify.com/album/x',
      'https://archive.org/details/tape',
      'https://drive.google.com.evil.example/file/d/abc',
      '',
    ]) {
      expect(isImportInput(input), isFalse, reason: input);
    }
    expect(firstWebLink('xem https://a.b/c?d=1 nhé'), 'https://a.b/c?d=1');
  });
}
