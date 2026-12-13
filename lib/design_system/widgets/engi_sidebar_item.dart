import 'package:flutter/material.dart';

import '../design_tokens.dart';

/// Identical navigation row metrics in both desktop workspaces.
class EngiSidebarItem extends StatelessWidget {
  const EngiSidebarItem({
    super.key, required this.label, required this.icon, required this.onTap,
    this.selected = false, this.count, this.countDescription = 'pending reviews', this.accentCount = false,
    this.quietSelection = false, this.compact = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;
  final int? count;
  final String countDescription;
  final bool accentCount;
  final bool quietSelection, compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected && !quietSelection ? scheme.onPrimaryContainer : EngiColors.canvas;
    final selectedBackground = quietSelection ? EngiColors.accent.withValues(alpha: .16) : scheme.primaryContainer;
    final pending = count ?? 0;
    final item = Padding(
      padding: EdgeInsets.only(bottom: quietSelection ? 3 : EngiSpace.sm),
      child: Semantics(selected: selected, button: true, label: compact ? label : null, child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(EngiRadius.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(EngiRadius.sm),
          hoverColor: EngiColors.canvas.withValues(alpha: .09),
          focusColor: EngiColors.canvas.withValues(alpha: .13),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(color: selected ? selectedBackground : Colors.transparent,
              borderRadius: BorderRadius.circular(EngiRadius.sm)),
            constraints: const BoxConstraints(minHeight: 48),
            padding: EdgeInsets.symmetric(horizontal: compact ? 0 : quietSelection ? 12 : EngiSpace.md, vertical: 8),
            child: Stack(alignment: AlignmentDirectional.centerStart, children: [
              if (quietSelection && selected)
                PositionedDirectional(start: 0, top: 3, bottom: 3, child: Container(width: 3,
                  decoration: BoxDecoration(color: EngiColors.accent, borderRadius: BorderRadius.circular(3)))),
              Row(mainAxisAlignment: compact ? MainAxisAlignment.center : MainAxisAlignment.start, children: [
              if (quietSelection && !compact) const SizedBox(width: 6),
              Icon(icon, size: 21, color: quietSelection && selected ? EngiColors.accent : foreground),
              if (!compact) ...[
                const SizedBox(width: 12),
                Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: foreground))),
              ],
              if (!compact && pending > 0) ...[
                const SizedBox(width: 4),
                Tooltip(message: '$pending $countDescription', child: AnimatedSwitcher(
                  duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 220),
                  transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                  child: DecoratedBox(key: ValueKey(pending),
                    decoration: BoxDecoration(color: accentCount
                      ? (selected ? EngiColors.accentDark : EngiColors.accent)
                      : foreground.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(20)),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      child: Text(pending > 99 ? '99+' : '$pending',
                        style: TextStyle(color: accentCount
                          ? (selected ? Colors.white : EngiColors.accentInk) : foreground,
                          fontWeight: FontWeight.w700, fontSize: 12, height: 1.1))),
                  ),
                )),
              ],
            ]),
            ]),
          ),
        ),
      )),
    );
    return compact ? Tooltip(message: label, child: item) : item;
  }
}
