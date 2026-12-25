import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_tokens.dart';

typedef FloatingNavItem = ({IconData icon, String label});

/// The app's tab bar: a floating pill where the open tab carries the brand
/// colour and its name, and the others show their icon.
class FloatingNavBar extends StatelessWidget {
  const FloatingNavBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<FloatingNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _inset = 8.0;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280);
    const curve = Curves.easeOutCubic;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Container(
        height: 66,
        padding: const EdgeInsets.all(_inset),
        decoration: BoxDecoration(
          color: tokens.surface2.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(33),
          border: Border.all(
            color: tokens.lineSoft,
            strokeAlign: BorderSide.strokeAlignOutside,
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x80000000),
              blurRadius: 28,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final others = items.length - 1;
            final idle = math.max(48.0, width * 10 / (others * 10 + 24));
            final open = width - idle * others;
            return Stack(
              children: [
                AnimatedPositioned(
                  duration: duration,
                  curve: curve,
                  left: idle * selectedIndex,
                  width: open,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(25),
                    ),
                  ),
                ),
                Material(
                  type: MaterialType.transparency,
                  child: Row(
                    children: [
                      for (final (index, item) in items.indexed)
                        AnimatedContainer(
                          duration: duration,
                          curve: curve,
                          width: index == selectedIndex ? open : idle,
                          child: _Tab(
                            item: item,
                            tight: open < 100,
                            selected: index == selectedIndex,
                            onTap: () => onSelected(index),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.selected,
    required this.tight,
    required this.onTap,
  });

  final FloatingNavItem item;
  final bool selected;

  /// Too narrow for icon and name together at a readable size.
  final bool tight;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.tokens;
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Tooltip(
        message: item.label,
        excludeFromSemantics: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(25),
          child: Center(
            child: selected
                ? Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (!tight) ...[
                            Icon(item.icon, color: tokens.accentInk),
                            const SizedBox(width: 8),
                          ],
                          Text(
                            item.label,
                            maxLines: 1,
                            style: AppText.body.copyWith(
                              color: tokens.accentInk,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : Icon(
                    item.icon,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
          ),
        ),
      ),
    );
  }
}

/// Holds the floating bars over a fade, so list text does not clash with them.
class FloatingBars extends StatelessWidget {
  const FloatingBars({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final ground = Theme.of(context).colorScheme.surface;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [0, 0.7],
                  colors: [ground.withValues(alpha: 0), ground],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          child: Padding(
            padding: const EdgeInsets.only(top: AppSpace.lg),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ],
    );
  }
}
