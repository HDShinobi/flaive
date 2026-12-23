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
      'https://l.facebook.com/l.php?u=https%3A%2F%2Fdrive.google.com%2Ffile%2Fd%2Fabc%2Fview%3Fusp%3Dsharing&h=AU_x&c[0]=AU-y',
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

  test('addresses wrapped by Facebook or Google are unwrapped', () {
    for (final (input, expected) in [
      ('https://l.facebook.com/l.php?u=https%3A%2F%2Ftransfer.it%2Ft%2FdFc9CDghxLaS%3Ffbclid%3DIw&h=AU&__tn__=-UK-R&c[0]=AU',
        'https://transfer.it/t/dFc9CDghxLaS?fbclid=Iw'),
      ('https://www.google.com/url?q=https://archive.org/details/tape&sa=D', 'https://archive.org/details/tape'),
      ('https://www.google.com/search?q=https://a.b/c', 'https://www.google.com/search?q=https://a.b/c'),
      ('https://l.facebook.com/l.php?h=AU', 'https://l.facebook.com/l.php?h=AU'),
      ('https://l.facebook.com/l.php?u=javascript%3Aalert(1)', 'https://l.facebook.com/l.php?u=javascript%3Aalert(1)'),
      ('https://l.facebook.com/l.php?u=%E0%A4%A', 'https://l.facebook.com/l.php?u=%E0%A4%A'),
    ]) {
      expect(firstWebLink(input), expected, reason: input);
    }
  });
}
