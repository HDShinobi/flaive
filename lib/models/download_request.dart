import 'metadata_separators.dart';

class DownloadRequest {
  final String trackName, artistName, outputDir;
  final String? itemId, albumName, albumArtist, isrc, spotifyId, qobuzId,
      tidalId, coverUrl, releaseDate, composer, quality, source, service,
      filenameFormat, downloadRoot;
  final int? durationMs, trackNumber, discNumber, totalTracks, totalDiscs;
  final bool useExtensions, useFallback, embedMetadata, embedMaxQualityCover,
      embedLyrics, writeLrcSidecar, redownloadFakeHiRes, saveFolderCover;

  /// Tells the engine/extension we want a container we can read as lossless.
  /// Set when the picked quality is FLAC and the source is known to deliver it
  /// wrapped in MP4 (see InstalledExtension.requiresContainerConversion).
  final bool requiresContainerConversion;
  final bool bypassDuplicateCheck;
  final bool autoConvertDownloads;
  final String autoConvertFormat, autoConvertBitrate;
  final int autoConvertMaxBitDepth, autoConvertMaxSampleRate;

  // SpotiFLAC metadata fields for embedding into audio file tags.
  final String? genre;
  final String? label;
  final String? copyright;

  final bool? explicit;
  final String? upc, albumType, deezerId;
  final int? playlistPosition;
  final int coverMaxDimension;

  // SpotiFLAC contract fields with defaults matching SpotiFLAC's defaults.
  final String artistTagMode;
  final MetadataSeparators metadataSeparators;

  /// Keys from `optionalDownloadTags` the engine must not write to the file.
  final Set<String> excludedDownloadTags;
  final String lyricsMode;
  final String songLinkRegion;

  const DownloadRequest({
    required this.trackName, required this.artistName, required this.outputDir,
    this.itemId,
    this.downloadRoot,
    this.bypassDuplicateCheck = false,
    this.albumName, this.albumArtist, this.isrc, this.spotifyId, this.qobuzId,
    this.tidalId, this.coverUrl, this.releaseDate, this.composer,
    this.durationMs, this.trackNumber, this.discNumber, this.totalTracks,
    this.totalDiscs, this.quality, this.source, this.service,
    // Basename only. The engine flattens any `/` here into a space, so folder
    // layout is resolved separately (see services/download_paths.dart).
    this.filenameFormat = '{artist} - {title}',
    this.useExtensions = true,
    this.useFallback = true,
    this.embedMetadata = true,
    this.embedMaxQualityCover = true,
    this.embedLyrics = true,
    this.writeLrcSidecar = false,
    this.saveFolderCover = false,
    this.redownloadFakeHiRes = false,
    this.autoConvertDownloads = false,
    this.autoConvertFormat = 'flac',
    this.autoConvertBitrate = '320k',
    this.autoConvertMaxBitDepth = 16,
    this.autoConvertMaxSampleRate = 48000,
    this.requiresContainerConversion = false,
    this.genre,
    this.label,
    this.copyright,
    this.explicit,
    this.upc,
    this.albumType,
    this.deezerId,
    this.playlistPosition,
    // Upstream embeddedCoverMaxDimension default: 0 keeps the original size.
    this.coverMaxDimension = 0,
    this.artistTagMode = 'joined',
    this.metadataSeparators = const MetadataSeparators(),
    this.excludedDownloadTags = const {},
    this.lyricsMode = 'embed',
    this.songLinkRegion = 'US',
  });

  Map<String, dynamic> toJson() => {
        'contract_version': 1,
        'track_name': trackName,
        'artist_name': artistName,
        'output_dir': outputDir,
        if (downloadRoot != null) 'download_root': downloadRoot,
        if (bypassDuplicateCheck) 'bypass_duplicate_check': true,
        if (itemId != null) 'item_id': itemId,
        if (albumName != null) 'album_name': albumName,
        if (albumArtist != null) 'album_artist': albumArtist,
        if (isrc != null) 'isrc': isrc,
        if (trackNumber != null) 'track_number': trackNumber,
        if (discNumber != null) 'disc_number': discNumber,
        if (totalTracks != null) 'total_tracks': totalTracks,
        if (totalDiscs != null) 'total_discs': totalDiscs,
        if (releaseDate != null) 'release_date': releaseDate,
        if (composer != null) 'composer': composer,
        if (spotifyId != null && spotifyId!.isNotEmpty) 'spotify_id': spotifyId,
        if (qobuzId != null && qobuzId!.isNotEmpty) 'qobuz_id': qobuzId,
        if (tidalId != null && tidalId!.isNotEmpty) 'tidal_id': tidalId,
        if (coverUrl != null && coverUrl!.isNotEmpty) 'cover_url': coverUrl,
        if (durationMs != null) 'duration_ms': durationMs,
        if (quality != null) 'quality': quality,
        if (source != null) 'source': source,
        if (service != null && service!.isNotEmpty) 'service': service,
        if (genre != null && genre!.isNotEmpty) 'genre': genre,
        if (label != null && label!.isNotEmpty) 'label': label,
        if (copyright != null && copyright!.isNotEmpty) 'copyright': copyright,
        if (explicit != null) 'explicit': explicit,
        if (upc != null && upc!.trim().isNotEmpty) 'upc': upc,
        if (albumType != null && albumType!.trim().isNotEmpty)
          'album_type': albumType,
        if (deezerId != null && deezerId!.trim().isNotEmpty) 'deezer_id': deezerId,
        if (playlistPosition != null && playlistPosition! > 0)
          'playlist_position': playlistPosition,
        'cover_max_dimension': coverMaxDimension,
        'filename_format': filenameFormat,
        'requires_container_conversion': requiresContainerConversion,
        'use_extensions': useExtensions,
        'use_fallback': useFallback,
        'embed_metadata': embedMetadata,
        'embed_max_quality_cover': embedMaxQualityCover,
        'embed_lyrics': embedLyrics,
        'write_lrc_sidecar': writeLrcSidecar,
        'save_folder_cover': saveFolderCover,
        'redownload_fake_hires': redownloadFakeHiRes,
        'auto_convert_downloads': autoConvertDownloads,
        'auto_convert_format': autoConvertFormat,
        'auto_convert_bitrate': autoConvertBitrate,
        'auto_convert_max_bit_depth': autoConvertMaxBitDepth,
        'auto_convert_max_sample_rate': autoConvertMaxSampleRate,
        'artist_tag_mode': artistTagMode,
        if (!metadataSeparators.isDefault)
          'metadata_separators': metadataSeparators.toJson(),
        if (excludedDownloadTags.isNotEmpty)
          'excluded_download_tags': excludedDownloadTags.toList(),
        'lyrics_mode': lyricsMode,
        'songlink_region': songLinkRegion,
      };
}
