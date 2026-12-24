import 'package:flutter/material.dart';

import 'cover_art.dart';

/// How dark the ground colour lies over a cover at height [y].
///
/// Light text needs at least 0.62 to reach 4.5:1 on a pure white cover and
/// muted text 0.71, so everything from [textTop] down gets [kTextShade].
@visibleForTesting
double coverShadeAt(
  double y, {
  required double textTop,
  required double solidFrom,
  double topShade = kTopShade,
  double topHold = 0,
}) {
  final top =
      topShade * (1 - ((y - topHold) / kTopShadeExtent).clamp(0.0, 1.0));
  final double text;
  if (y >= textTop) {
    final span = solidFrom - textTop;
    text = span <= 0
        ? 1
        : kTextShade +
              (1 - kTextShade) * ((y - textTop) / span).clamp(0.0, 1.0);
  } else {
    final t = 1 - ((textTop - y) / kTextFade).clamp(0.0, 1.0);
    text = kTextShade * t * t * (3 - 2 * t);
  }
  return top > text ? top : text;
}

const kTextShade = 0.72;
const kTextFade = 150.0;
const kTopShade = 0.55;
const kTopShadeExtent = 130.0;

/// A full-width cover that runs behind [child] and fades into the ground
/// colour. The shade follows the height of [child], so long titles and large
/// text stay readable on any artwork.
class CoverLead extends StatefulWidget {
  const CoverLead({
    super.key,
    this.url,
    this.path,
    this.heroTag,
    this.fallbackIcon = Icons.album_outlined,
    this.alignment = Alignment.center,
    this.topShade = kTopShade,
    this.topHold = 0,
    this.solidBottom = 72,
    this.ground,
    required this.artSpace,
    required this.child,
  });

  final String? url;
  final String? path;
  final Object? heroTag;
  final IconData fallbackIcon;
  final Alignment alignment;
  final double topShade;

  /// Height from the top that keeps the full [topShade], for text up there.
  final double topHold;

  /// Height at the bottom of [child] that sits on plain ground.
  final double solidBottom;

  /// Colour the cover fades into. Defaults to the page background.
  final Color? ground;

  /// Clear artwork above [child], status bar included.
  final double artSpace;
  final Widget child;

  /// Clear artwork height that suits both a phone upright and on its side.
  static double artSpaceOf(BuildContext context) {
    final media = MediaQuery.of(context);
    final byWidth = media.size.width * 0.56;
    final byHeight = media.size.height * 0.30;
    return media.padding.top + (byWidth < byHeight ? byWidth : byHeight);
  }

  @override
  State<CoverLead> createState() => _CoverLeadState();
}

class _CoverLeadState extends State<CoverLead> {
  /// The list's cover that flew here, already decoded. It stays underneath, or
  /// the page would blink grey until its own larger picture is ready.
  CoverArt? _landed;

  Widget _cover(BuildContext context, {Widget? under}) {
    final art = CoverArt(
      url: widget.url,
      path: widget.path,
      decodeWidth: MediaQuery.sizeOf(context).width,
      alignment: widget.alignment,
      fallbackIcon: widget.fallbackIcon,
      quiet: under != null,
    );
    return under == null
        ? art
        : Stack(fit: StackFit.expand, children: [under, art]);
  }

  Widget _fly(
    BuildContext context,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext from,
    BuildContext to,
  ) {
    if (direction == HeroFlightDirection.pop) return (to.widget as Hero).child;
    final listCover = (from.widget as Hero).child;
    if (listCover is CoverArt) _landed = listCover.filling(widget.alignment);
    return _cover(context, under: listCover);
  }

  @override
  Widget build(BuildContext context) {
    final tag = widget.heroTag;
    final cover = tag == null
        ? _cover(context)
        : Hero(
            tag: tag,
            flightShuttleBuilder: _fly,
            // Built again on landing, after [_fly] has set [_landed].
            child: Builder(
              builder: (context) => _cover(context, under: _landed),
            ),
          );

    return Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          // Ends inside the shade: at a fractional height the picture would
          // otherwise round one pixel past it and show as a hairline.
          bottom: widget.solidBottom + 2,
          child: ExcludeSemantics(child: cover),
        ),
        Positioned.fill(
          child: IgnorePointer(
            child: CustomPaint(
              painter: _ShadePainter(
                color: widget.ground ?? Theme.of(context).colorScheme.surface,
                textTop: widget.artSpace,
                solidBottom: widget.solidBottom,
                topShade: widget.topShade,
                topHold: widget.topHold,
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.only(top: widget.artSpace),
          child: SizedBox(width: double.infinity, child: widget.child),
        ),
      ],
    );
  }
}

class _ShadePainter extends CustomPainter {
  const _ShadePainter({
    required this.color,
    required this.textTop,
    required this.solidBottom,
    required this.topShade,
    required this.topHold,
  });

  final Color color;
  final double textTop;
  final double solidBottom;
  final double topShade;
  final double topHold;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    const steps = 32;
    // One step before the cover's edge, so the edge never shows as a hairline.
    final solidFrom = size.height - solidBottom - size.height / steps - 2;
    final stops = [for (var i = 0; i <= steps; i++) i / steps];
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: stops,
          colors: [
            for (final stop in stops)
              color.withValues(
                alpha: coverShadeAt(
                  stop * size.height,
                  textTop: textTop,
                  solidFrom: solidFrom,
                  topShade: topShade,
                  topHold: topHold,
                ),
              ),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_ShadePainter old) =>
      old.color != color ||
      old.textTop != textTop ||
      old.solidBottom != solidBottom ||
      old.topShade != topShade ||
      old.topHold != topHold;
}
