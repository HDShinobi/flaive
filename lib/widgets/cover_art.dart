import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

/// Lets tests show real pictures without network or disk access.
@visibleForTesting
ImageProvider Function(String source)? debugCoverProvider;

/// Artwork from a remote [url] or a local file [path], either of which may name
/// a bundled asset instead. Shows a quiet placeholder while loading and
/// [fallbackIcon] when there is no picture.
class CoverArt extends StatelessWidget {
  const CoverArt({
    super.key,
    this.url,
    this.path,
    this.size,
    this.decodeWidth,
    this.radius = 0,
    this.alignment = Alignment.center,
    this.fallbackIcon = Icons.album_outlined,
    this.quiet = false,
  });

  final String? url;
  final String? path;

  /// Side of a square cover. Null fills the parent.
  final double? size;

  /// Logical width to decode at when [size] is null. Fixed rather than read
  /// from layout, so a cover in flight between pages is not decoded again.
  final double? decodeWidth;
  final double radius;
  final Alignment alignment;
  final IconData fallbackIcon;

  /// Shows nothing until the picture is ready, for a cover laid over another.
  final bool quiet;

  /// The same decoded picture, filling its parent with square corners.
  CoverArt filling(Alignment alignment) => CoverArt(
    url: url,
    path: path,
    decodeWidth: size ?? decodeWidth,
    alignment: alignment,
    fallbackIcon: fallbackIcon,
  );

  @override
  Widget build(BuildContext context) {
    final width = size ?? decodeWidth ?? 480;
    final pixels = (width * MediaQuery.devicePixelRatioOf(context))
        .clamp(1, 1400)
        .round();
    final fade = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final source = _present(path) ?? _present(url);
    final debugProvider = debugCoverProvider;

    final Widget picture;
    if (source == null) {
      picture = _fallback(context);
    } else if (debugProvider != null || !source.startsWith('http')) {
      picture = Image(
        image: ResizeImage(
          debugProvider?.call(source) ??
              (source.startsWith('assets/')
                      ? AssetImage(source)
                      : FileImage(File(source)))
                  as ImageProvider,
          width: pixels,
          allowUpscaling: false,
        ),
        fit: BoxFit.cover,
        alignment: alignment,
        gaplessPlayback: true,
        errorBuilder: (context, _, _) => _fallback(context),
      );
    } else {
      picture = CachedNetworkImage(
        imageUrl: source,
        useOldImageOnUrlChange: true,
        memCacheWidth: pixels,
        fit: BoxFit.cover,
        alignment: alignment,
        fadeInDuration: fade,
        fadeOutDuration: fade,
        placeholder: (context, _) => quiet
            ? const SizedBox.expand()
            : ColoredBox(color: context.tokens.surface3),
        errorWidget: (context, _, _) => _fallback(context),
      );
    }

    final box = SizedBox(
      width: size ?? double.infinity,
      height: size ?? double.infinity,
      child: picture,
    );
    return radius == 0
        ? box
        : ClipRRect(borderRadius: BorderRadius.circular(radius), child: box);
  }

  static String? _present(String? value) =>
      value == null || value.isEmpty ? null : value;

  Widget _fallback(BuildContext context) => quiet
      ? const SizedBox.expand()
      : ColoredBox(
          color: context.tokens.surface3,
          child: Center(
            child: Icon(
              fallbackIcon,
              size: size == null ? 72 : size! * 0.46,
              color: context.tokens.muted2,
            ),
          ),
        );
}
