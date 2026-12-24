import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/app_localizations.dart';
import '../models/whats_new.dart';
import '../providers/whats_new_provider.dart';
import '../theme/app_tokens.dart';
import 'whats_new_picture.dart';

/// Opens the sheet on the root navigator and records any dismissal.
Future<void> showWhatsNew(
  BuildContext context,
  WidgetRef ref,
  WhatsNewEntry entry, {
  void Function(ModalRoute<void> route)? onOpened,
}) async {
  final store = ref.read(whatsNewStoreProvider);
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (context) {
      onOpened?.call(ModalRoute.of<void>(context)!);
      onOpened = null;
      return FractionallySizedBox(
        heightFactor: 0.84,
        child: WhatsNewSheet(entry: entry),
      );
    },
  );
  await store.markSeen(entry.version);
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
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(
        AppSpace.sm,
        0,
        AppSpace.sm,
        AppSpace.lg,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scrollHeader = constraints.maxHeight < 320;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!scrollHeader) header,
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
                            if (scrollHeader) header,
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
                            const SizedBox(height: AppSpace.sm),
                            Text(card.body(t), style: AppText.body),
                            if (card.picture case final picture?) ...[
                              const SizedBox(height: AppSpace.lg),
                              WhatsNewPictureView(picture),
                            ],
                            if (index == count - 1 &&
                                entry.extraLine != null) ...[
                              const SizedBox(height: AppSpace.md),
                              Text(entry.extraLine!(t), style: AppText.body),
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
              FilledButton(
                onPressed: _advance,
                child: Text(
                  _index == count - 1 ? t.whatsNewDone : t.whatsNewNext,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
