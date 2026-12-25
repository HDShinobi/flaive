import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_tokens.dart';
import 'cover_lead.dart';

/// A pushed page led by a full-width cover. The cover scrolls away with the
/// content, and a bar carrying [title] fades in once the big title is gone.
class CoverPage extends StatefulWidget {
  const CoverPage({
    super.key,
    required this.title,
    this.url,
    this.path,
    this.heroTag,
    this.fallbackIcon = Icons.album_outlined,
    this.alignment = Alignment.center,
    this.solidBottom = 72,
    this.actions = const [],
    required this.lead,
    required this.slivers,
  });

  final String title;
  final String? url;
  final String? path;
  final Object? heroTag;
  final IconData fallbackIcon;
  final Alignment alignment;
  final double solidBottom;
  final List<Widget> actions;

  /// Text and buttons that sit over the lower part of the cover.
  final Widget lead;
  final List<Widget> slivers;

  @override
  State<CoverPage> createState() => _CoverPageState();
}

class _CoverPageState extends State<CoverPage> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final artSpace = CoverLead.artSpaceOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        children: [
          CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(
                child: CoverLead(
                  url: widget.url,
                  path: widget.path,
                  heroTag: widget.heroTag,
                  fallbackIcon: widget.fallbackIcon,
                  alignment: widget.alignment,
                  solidBottom: widget.solidBottom,
                  artSpace: artSpace,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: widget.lead,
                  ),
                ),
              ),
              ...widget.slivers,
              SliverToBoxAdapter(
                child: SizedBox(height: context.bottomInset + 16),
              ),
            ],
          ),
          Positioned(top: 0, left: 0, right: 0, child: _bar(artSpace)),
        ],
      ),
    );
  }

  Widget _bar(double artSpace) {
    final scheme = Theme.of(context).colorScheme;
    final top = MediaQuery.paddingOf(context).top;
    // Offset at which the big title starts to slide under the bar.
    final meet = artSpace - top - kToolbarHeight;

    return ListenableBuilder(
      listenable: _scroll,
      builder: (context, _) {
        final offset = _scroll.hasClients ? _scroll.offset : 0.0;
        final ground = ((offset - meet + 48) / 48).clamp(0.0, 1.0);
        final title = ((offset - meet - 16) / 32).clamp(0.0, 1.0);
        return Material(
          color: scheme.surface.withValues(alpha: ground),
          child: Padding(
            padding: EdgeInsets.only(top: top, left: 8, right: 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kToolbarHeight),
              child: Row(
                children: [
                  if (Navigator.canPop(context))
                    RoundIconButton(
                      icon: Icons.arrow_back,
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).backButtonTooltip,
                      onPressed: () => Navigator.maybePop(context),
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    // Left out while hidden, so it is not read out twice.
                    child: title == 0
                        ? const SizedBox.shrink()
                        : Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.section.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.onSurface.withValues(alpha: title),
                            ),
                          ),
                  ),
                  ...widget.actions,
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Text that is already very large grows only a little with the system text
/// size; at full scale it would push everything else off a small screen.
class BigText extends StatelessWidget {
  const BigText(this.text, {super.key, required this.style, this.maxLines = 2});

  final String text;
  final TextStyle style;
  final int maxLines;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.15,
    child: Text.rich(
      accentSafeSpan(text, style),
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: style.copyWith(color: Theme.of(context).colorScheme.onSurface),
    ),
  );
}

/// In Roboto the accent of "ì" and "ĩ" runs under the bar of a T, V or F even
/// at normal spacing, and tight titles make it worse. Opens only those pairs.
TextSpan accentSafeSpan(String text, TextStyle style) {
  final pairs = RegExp('[FPTVWY](?=[ìĩ])').allMatches(text);
  if (pairs.isEmpty) return TextSpan(text: text);
  final loose = TextStyle(letterSpacing: (style.fontSize ?? 14) * 0.05);
  final spans = <TextSpan>[];
  var end = 0;
  for (final pair in pairs) {
    spans
      ..add(TextSpan(text: text.substring(end, pair.start)))
      ..add(TextSpan(text: pair[0], style: loose));
    end = pair.end;
  }
  return TextSpan(children: [...spans, TextSpan(text: text.substring(end))]);
}

/// The big title of a [CoverPage]. Long names step down one size, so they
/// neither break inside a word nor push the tracks off the screen.
class LeadTitle extends StatelessWidget {
  const LeadTitle(this.text, {super.key, this.large = false});

  final String text;

  /// One size up, for the page that opens the app.
  final bool large;

  @override
  Widget build(BuildContext context) {
    final longestWord = text
        .split(RegExp(r'\s+'))
        .fold(0, (n, word) => word.length > n ? word.length : n);
    final small = longestWord > 11 || text.length > 30;
    return Semantics(
      header: true,
      child: BigText(
        text,
        maxLines: 4,
        style: small
            ? AppText.pageTitle
            : large && text.length <= 20
            ? AppText.hero
            : AppText.display,
      ),
    );
  }
}

/// An icon on a dark disc, readable over any artwork.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    icon: Icon(icon, size: 22),
    tooltip: tooltip,
    onPressed: onPressed,
    style: IconButton.styleFrom(
      foregroundColor: Theme.of(context).colorScheme.onSurface,
      backgroundColor: Colors.black.withValues(alpha: 0.5),
      disabledBackgroundColor: Colors.black.withValues(alpha: 0.5),
      minimumSize: const Size.square(44),
      tapTargetSize: MaterialTapTargetSize.padded,
    ),
  );
}

/// Title of a group of cards or rows on a cover-led page.
class SectionHeading extends StatelessWidget {
  const SectionHeading(this.title, {super.key, this.horizontal = 20});

  final String title;
  final double horizontal;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(horizontal, 28, horizontal, 12),
    child: Semantics(
      header: true,
      child: Text(
        title,
        style: AppText.heading.copyWith(
          color: Theme.of(context).colorScheme.onSurface,
        ),
      ),
    ),
  );
}
