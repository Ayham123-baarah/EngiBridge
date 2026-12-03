import 'package:flutter/material.dart';

import '../design_tokens.dart';
import 'engi_hover.dart';

/// Identical navigation row metrics in both desktop workspaces.
class EngiSidebarItem extends StatelessWidget {
  const EngiSidebarItem({
    super.key, required this.label, required this.icon, required this.onTap,
    this.selected = false, this.count, this.countDescription = 'pending reviews', this.accentCount = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;
  final int? count;
  final String countDescription;
  final bool accentCount;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? scheme.onPrimaryContainer : EngiColors.canvas;
    final pending = count ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: EngiSpace.sm),
      child: EngiHover(scale: 1.015, child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(EngiRadius.sm),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(EngiRadius.sm),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: EngiSpace.md, vertical: 12),
            child: Row(children: [
              Icon(icon, size: 21, color: foreground),
              const SizedBox(width: 12),
              Expanded(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: foreground))),
              if (pending > 0) ...[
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
          ),
        ),
      )),
    );
  }
}
