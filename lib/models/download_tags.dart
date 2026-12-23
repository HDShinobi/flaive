/// Tags the user may leave out of downloaded files. The keys are the engine's
/// `excluded_download_tags` values; it ignores any other key.
const optionalDownloadTags = [
  'genre', 'composer', 'comment', 'label', 'copyright', 'isrc', 'upc',
];

/// Vorbis key our own FFmpeg tagger writes for each optional tag.
const _vorbisKeys = {
  'genre': 'GENRE',
  'composer': 'COMPOSER',
  'comment': 'COMMENT',
  'label': 'ORGANIZATION',
  'copyright': 'COPYRIGHT',
  'isrc': 'ISRC',
  'upc': 'BARCODE',
};

/// Drops [excluded] tags from a map that replaces every tag in the file.
void removeExcludedVorbisTags(
  Map<String, String> metadata,
  Set<String> excluded,
) {
  for (final tag in excluded) {
    metadata.remove(_vorbisKeys[tag]);
  }
}
