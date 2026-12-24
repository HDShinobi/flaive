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
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: AppSpace.lg),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    for (final (index, card) in entry.cards.indexed) ...[
                      if (index > 0) const SizedBox(height: AppSpace.lg),
                      _FeatureCard(card),
                    ],
                    if (entry.extraLine case final extraLine?) ...[
                      const SizedBox(height: AppSpace.lg),
                      Text(
                        extraLine(t),
                        textAlign: TextAlign.center,
                        style: AppText.body.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppSpace.md),
            FilledButton(onPressed: _close, child: Text(t.whatsNewDone)),
          ],
        ),
      ),
    );
  }
}

/// One feature in its own frame, so neighbouring features stay apart.
class _FeatureCard extends StatelessWidget {
  const _FeatureCard(this.card);

  final WhatsNewCard card;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final tokens = context.tokens;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: tokens.surface3,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(AppSpace.sm),
                decoration: BoxDecoration(
                  color: tokens.accentSoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(card.icon, size: 20, color: colors.primary),
              ),
              const SizedBox(width: AppSpace.md),
              Expanded(child: Text(card.title(t), style: AppText.section)),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            card.body(t),
            style: AppText.body.copyWith(color: colors.onSurfaceVariant),
          ),
          if (card.picture case final picture?) ...[
            const SizedBox(height: AppSpace.md),
            WhatsNewPictureView(picture),
          ],
        ],
      ),
    );
  }
}
