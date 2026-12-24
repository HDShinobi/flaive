import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../models/whats_new.dart';
import '../providers/whats_new_provider.dart';
import '../services/app_log.dart';
import '../theme/app_tokens.dart';
import 'whats_new_picture.dart';

/// Opens the sheet on the root navigator and records any dismissal.
Future<void> showWhatsNew(
  BuildContext context,
  WidgetRef ref,
  WhatsNewEntry entry,
) async {
  final store = ref.read(whatsNewStoreProvider);
  final navigator = Navigator.of(context, rootNavigator: true);
  final labels = MaterialLocalizations.of(context);
  final route = ModalBottomSheetRoute<void>(
    capturedThemes: InheritedTheme.capture(
      from: context,
      to: navigator.context,
    ),
    barrierLabel: labels.scrimLabel,
    barrierOnTapHint: labels.scrimOnTapHint(labels.bottomSheetLabel),
    modalBarrierColor: Theme.of(context).bottomSheetTheme.modalBarrierColor,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => FractionallySizedBox(
      heightFactor: 0.84,
      child: WhatsNewSheet(entry: entry),
    ),
  );
  await ref.read(whatsNewSheetRouteProvider).push(navigator, route);
  try {
    await store.markSeen(entry.version);
  } catch (e) {
    AppLog.instance.add(
      LogLevel.warning,
      'WhatsNew',
      'Could not mark ${entry.version} as seen: $e',
    );
  }
}

class WhatsNewSheet extends StatefulWidget {
  const WhatsNewSheet({super.key, required this.entry});

  final WhatsNewEntry entry;

  @override
  State<WhatsNewSheet> createState() => _WhatsNewSheetState();
}

class _WhatsNewSheetState extends State<WhatsNewSheet> {
  final _controller = PageController();
  int _index = 0;
  bool _moving = false;
  bool _closing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _advance() async {
    if (_moving || _closing) return;
    if (_index == widget.entry.cards.length - 1) {
      _closing = true;
      Navigator.of(context).pop();
      return;
    }
    _moving = true;
    try {
      await _controller.nextPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    } finally {
      _moving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final entry = widget.entry;
    final count = entry.cards.length;
    final header = Column(
      children: [
        Text(
          '${t.appTitle.toUpperCase()} ${entry.version}',
          style: context.tokens.mono.copyWith(color: colors.primary),
        ),
        Semantics(
          header: true,
          child: Text(t.whatsNewTitle, style: AppText.pageTitle),
        ),
        const SizedBox(height: AppSpace.lg),
      ],
    );
    Widget inset(Widget child, [double side = AppSpace.lg]) => Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: child,
    );

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpace.lg),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scrollHeader = constraints.maxHeight < 320;
          // Leave 304 logical pixels for the illustrated track tiles at 320.
          final pictureInset = constraints.maxWidth < 304 + 2 * AppSpace.lg
              ? AppSpace.sm
              : AppSpace.lg;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!scrollHeader) inset(header),
              Expanded(
                child: Semantics(
                  value: t.whatsNewPage(_index + 1, count),
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: count,
                    onPageChanged: (index) => setState(() => _index = index),
                    itemBuilder: (context, index) {
                      final card = entry.cards[index];
                      return SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (scrollHeader) inset(header),
                            inset(
                              Row(
                                children: [
                                  Icon(card.icon, color: colors.primary),
                                  const SizedBox(width: AppSpace.sm),
                                  Expanded(
                                    child: Text(
                                      card.title(t),
                                      style: AppText.section,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: AppSpace.sm),
                            inset(Text(card.body(t), style: AppText.body)),
                            if (card.picture case final picture?) ...[
                              const SizedBox(height: AppSpace.lg),
                              inset(WhatsNewPictureView(picture), pictureInset),
                            ],
                            if (index == count - 1 &&
                                entry.extraLine != null) ...[
                              const SizedBox(height: AppSpace.md),
                              inset(
                                Text(entry.extraLine!(t), style: AppText.body),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
              if (count > 1)
                ExcludeSemantics(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < count; i++)
                        Container(
                          margin: const EdgeInsets.symmetric(
                            horizontal: AppSpace.xs,
                            vertical: AppSpace.md,
                          ),
                          width: AppSpace.sm,
                          height: AppSpace.sm,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: i == _index
                                ? colors.primary
                                : colors.outlineVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              inset(
                FilledButton(
                  onPressed: _advance,
                  child: Text(
                    _index == count - 1 ? t.whatsNewDone : t.whatsNewNext,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
