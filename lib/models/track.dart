import '../utils/cover_reference.dart';

/// A search-result / downloadable track.
///
/// Fields mirror SpotiFLAC-Mobile's richer Track model (adopted for the fork)
/// so search results carry full metadata and the download request can forward
/// it. The extra fields are all optional, so existing call sites keep working.
class Track {
  final String id, name, artists;
  final String? albumName, albumArtist, coverUrl, isrc;
  final int? durationMs;

  /// Short (~30s) streaming preview URL, when the source provides one. Used by
  /// the in-list preview player; null/empty means no preview is available.
  final String? previewUrl;

  // Rich metadata from the metadata-provider search JSON.
  final String? source; // provider/extension id that returned this result
  final int? trackNumber, discNumber, totalTracks, totalDiscs;
  final String? releaseDate, composer;
  final String? audioQuality; // e.g. "HiFi", "Lossless", "Hi-Res" (badge)
  final String? audioModes; // e.g. "DOLBY_ATMOS"

  // Navigation IDs — used to open artist/album screens.
  final String? artistId;
  final String? albumId;

  // Optional metadata for embedding into downloaded file tags.
  final String? genre;
  final String? label;
  final String? copyright;

  final bool? explicit;
  final String? upc, albumType, deezerId;
  final int? playlistPosition;

  /// Where the exact file is, for a song listed from a pasted link: the
  /// importer's own description, passed back to it untouched. Null for every
  /// song that a provider looks up.
  final Map<String, dynamic>? importSource;

  const Track({
    required this.id,
    required this.name,
    required this.artists,
    this.albumName,
    this.albumArtist,
    this.coverUrl,
    this.isrc,
    this.durationMs,
    this.previewUrl,
    this.source,
    this.trackNumber,
    this.discNumber,
    this.totalTracks,
    this.totalDiscs,
    this.releaseDate,
    this.composer,
    this.audioQuality,
    this.audioModes,
    this.artistId,
    this.albumId,
    this.genre,
    this.label,
    this.copyright,
    this.explicit,
    this.upc,
    this.albumType,
    this.deezerId,
    this.playlistPosition,
    this.importSource,
  });

  Track withCover(String coverUrl) => Track(
    id: id,
    name: name,
    artists: artists,
    albumName: albumName,
    albumArtist: albumArtist,
    coverUrl: coverUrl,
    isrc: isrc,
    durationMs: durationMs,
    previewUrl: previewUrl,
    source: source,
    trackNumber: trackNumber,
    discNumber: discNumber,
    totalTracks: totalTracks,
    totalDiscs: totalDiscs,
    releaseDate: releaseDate,
    composer: composer,
    audioQuality: audioQuality,
    audioModes: audioModes,
    artistId: artistId,
    albumId: albumId,
    genre: genre,
    label: label,
    copyright: copyright,
    explicit: explicit,
    upc: upc,
    albumType: albumType,
    deezerId: deezerId,
    playlistPosition: playlistPosition,
    importSource: importSource,
  );

  bool get isSingle {
    final type = albumType?.trim().toLowerCase() ?? '';
    if (type == 'single' || type == 'ep') return true;
    if (type.isNotEmpty) return false;
    if (totalTracks == 1) return true;
    final album = albumName?.trim().toLowerCase();
    return (album == 'single' || album == 'singles') &&
        (totalTracks == null || totalTracks! <= 2);
  }

  factory Track.fromJson(Map<String, dynamic> j) {
    // duration may arrive as duration_ms (ms) or duration (seconds).
    final durMs = (j['duration_ms'] as num?)?.toInt() ??
        ((j['duration'] as num?) != null
            ? ((j['duration'] as num) * 1000).round()
            : null);
    return Track(
      id: (j['id'] ?? '').toString(),
      name: (j['name'] ?? '').toString(),
      artists:
          (j['artists'] ?? j['artist'] ?? j['artist_name'] ?? '').toString(),
      albumName: (j['album_name'] ?? j['album'])?.toString(),
      albumArtist: j['album_artist']?.toString(),
      coverUrl: normalizeCoverReference(j['cover_url']) ??
          normalizeCoverReference(j['images']) ??
          normalizeCoverReference(j['cover']),
      isrc: j['isrc']?.toString(),
      durationMs: durMs,
      previewUrl: () {
        final p = (j['preview_url'] ?? j['previewUrl'])?.toString();
        return (p != null && p.isNotEmpty) ? p : null;
      }(),
      source: (j['source'] ?? j['extension_id'] ?? j['provider_id'])?.toString(),
      trackNumber: (j['track_number'] as num?)?.toInt(),
      discNumber: ((j['disc_number'] ?? j['discNumber']) as num?)?.toInt(),
      totalTracks: (j['total_tracks'] as num?)?.toInt(),
      totalDiscs: ((j['total_discs'] ?? j['totalDiscs']) as num?)?.toInt(),
      releaseDate: j['release_date']?.toString(),
      composer: j['composer']?.toString(),
      audioQuality: j['audio_quality']?.toString(),
      audioModes: j['audio_modes']?.toString(),
      artistId: j['artist_id']?.toString(),
      albumId: j['album_id']?.toString(),
      genre: j['genre']?.toString(),
      label: j['label']?.toString(),
      copyright: j['copyright']?.toString(),
      explicit: _explicitFlag(j['explicit'] ?? j['is_explicit'] ?? j['isExplicit']),
      upc: _optionalText(j['upc'] ?? j['barcode']),
      albumType: _optionalText(j['album_type'] ?? j['albumType']),
      deezerId: _optionalText(j['deezer_id'] ?? j['deezerId']),
      playlistPosition: () {
        final value = j['playlist_position'] ?? j['playlistPosition'];
        final position = value is num ? value.toInt() : int.tryParse('$value');
        return position != null && position > 0 ? position : null;
      }(),
      importSource: j['import_source'] is Map
          ? Map<String, dynamic>.from(j['import_source'] as Map)
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'artists': artists,
    'album_name': albumName,
    'album_artist': albumArtist,
    'cover_url': coverUrl,
    'isrc': isrc,
    'duration_ms': durationMs,
    'preview_url': previewUrl,
    'source': source,
    'track_number': trackNumber,
    'disc_number': discNumber,
    'total_tracks': totalTracks,
    'total_discs': totalDiscs,
    'release_date': releaseDate,
    'composer': composer,
    'audio_quality': audioQuality,
    'audio_modes': audioModes,
    'artist_id': artistId,
    'album_id': albumId,
    'genre': genre,
    'label': label,
    'copyright': copyright,
    'explicit': explicit,
    'upc': upc,
    'album_type': albumType,
    'deezer_id': deezerId,
    'playlist_position': playlistPosition,
    if (importSource != null) 'import_source': importSource,
  };

  /// Quality label for a search badge (e.g. "Hi-Res"), or null if unknown.
  String? get qualityBadge {
    final q = audioQuality?.trim();
    return (q != null && q.isNotEmpty) ? q : null;
  }

  bool get isAtmos => (audioModes ?? '').toUpperCase().contains('DOLBY_ATMOS');

  /// True when a non-empty streaming preview URL is available.
  bool get hasPreview => previewUrl != null && previewUrl!.isNotEmpty;
}

String? _optionalText(dynamic value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty || text.toLowerCase() == 'null'
      ? null
      : text;
}

bool? _explicitFlag(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value == 1;
  if (value is! String) return null;
  final text = _optionalText(value)?.toLowerCase();
  return text == null ? null : text == 'true' || text == '1';
}
