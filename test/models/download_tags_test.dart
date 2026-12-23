import 'package:flutter_test/flutter_test.dart';
import 'package:lossless_music_download/models/download_tags.dart';

void main() {
  test('excluded tags are dropped under their Vorbis names', () {
    final metadata = {
      'TITLE': 'T', 'ISRC': 'I', 'GENRE': 'G', 'ORGANIZATION': 'L',
      'COPYRIGHT': 'C', 'COMPOSER': 'W',
    };
    removeExcludedVorbisTags(metadata, {'label', 'isrc', 'comment', 'upc'});
    expect(metadata, {'TITLE': 'T', 'GENRE': 'G', 'COPYRIGHT': 'C', 'COMPOSER': 'W'});
    removeExcludedVorbisTags(metadata, optionalDownloadTags.toSet());
    expect(metadata, {'TITLE': 'T'});
  });
}
