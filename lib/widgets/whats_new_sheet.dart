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
    isScrollControlled: false,
    scrollControlDisabledMaxHeightRatio: 0.92,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => WhatsNewSheet(entry: entry),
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
  bool _closing = false;

  void _close() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final entry = widget.entry;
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
          // Leave 304 logical pixels for the illustrated track tiles at 320.
          final pictureInset = constraints.maxWidth < 304 + 2 * AppSpace.lg
              ? AppSpace.sm
              : AppSpace.lg;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      inset(header),
                      for (final (index, card) in entry.cards.indexed) ...[
                        if (index > 0) const SizedBox(height: AppSpace.xl),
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
                          const SizedBox(height: AppSpace.md),
                          inset(WhatsNewPictureView(picture), pictureInset),
                        ],
                      ],
                      if (entry.extraLine case final extraLine?) ...[
                        const SizedBox(height: AppSpace.md),
                        inset(Text(extraLine(t), style: AppText.body)),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              inset(
                FilledButton(onPressed: _close, child: Text(t.whatsNewDone)),
              ),
            ],
          );
        },
      ),
    );
  }
}
