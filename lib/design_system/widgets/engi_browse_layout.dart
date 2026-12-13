import '../../l10n/engi_localization.dart';
import 'package:flutter/material.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';

/// Shared editorial title and action layout for the two browse workspaces.
class EngiBrowseHeading extends StatelessWidget {
  const EngiBrowseHeading({super.key, required this.eyebrow, required this.title,
    required this.subtitle, required this.actions, this.inlineAt = 680, this.compact = false});
  final String eyebrow, title, subtitle;
  final Widget actions;
  final double inlineAt;
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (eyebrow.isNotEmpty) ...[
        EngiText(eyebrow, style: theme.textTheme.labelSmall?.copyWith(
          color: theme.colorScheme.secondary, letterSpacing: 1.6, fontWeight: FontWeight.w800)),
        SizedBox(height: compact ? 3 : 8),
      ],
      EngiText(title, style: theme.textTheme.headlineMedium?.copyWith(
        fontSize: area.maxWidth >= 680 ? (compact ? 32 : 38) : 28,
        letterSpacing: -.7, fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
      SizedBox(height: compact ? 2 : 5),
      EngiText(subtitle, style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant)),
    ]);
    return SizedBox(width: double.infinity, child: area.maxWidth >= inlineAt
      ? Row(children: [Expanded(child: heading), const SizedBox(width: 24), actions])
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading, SizedBox(height: compact ? 8 : 14), actions,
      ]));
  });
}

/// Counts are optional until the corresponding browse data has loaded.
/// Content determines the height so two-line labels never get clipped.
class EngiBrowseCategoryTile extends StatelessWidget {
  const EngiBrowseCategoryTile({super.key, required this.label, required this.icon,
    required this.selected, required this.onTap, this.count, this.compact = false});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  final int? count;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final color = selected ? scheme.secondary : scheme.onSurfaceVariant;
    return Padding(padding: const EdgeInsets.only(bottom: 2),
      child: Semantics(selected: selected, button: true, child: Material(
        type: MaterialType.transparency,
        child: InkWell(onTap: onTap, borderRadius: BorderRadius.circular(EngiRadius.md),
          child: AnimatedContainer(
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
            constraints: BoxConstraints(minHeight: compact ? 34 : 36),
            padding: EdgeInsets.symmetric(horizontal: 8, vertical: compact ? 5 : 6),
            decoration: BoxDecoration(
              color: selected ? scheme.secondaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(EngiRadius.md),
              border: Border.all(color: selected ? scheme.secondary : Colors.transparent)),
            child: Row(children: [
              Icon(icon, size: compact ? 18 : 19, color: color),
              const SizedBox(width: 8),
              Expanded(child: EngiText(label, style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 13, height: 1.2, color: selected ? scheme.secondary : scheme.onSurface,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500))),
              if (count != null) ...[
                const SizedBox(width: 5),
                Container(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  constraints: const BoxConstraints(minWidth: 23),
                  decoration: BoxDecoration(color: color.withValues(alpha: .10),
                    borderRadius: BorderRadius.circular(20)),
                  child: Text('$count', textAlign: TextAlign.center,
                    style: theme.textTheme.labelSmall?.copyWith(color: color))),
              ],
            ]),
          ),
        ),
      )),
    );
  }
}

/// Shared geometry for Marketplace and Hardware Projects.
abstract final class EngiBrowseMetrics {
  static const double gap = 18;
  static const double sidebarGap = 20;
  static const double mediaHeight = 200;
  static const double cardRadius = 18;
  static const double bodyPadding = 14;
  static const double sidebarPadding = 12;
  static const double tabWidth = 200;

  static bool desktop(double width) => width >= 850;
  static double sidebarWidth(double width) => width >= 1050 ? 240 : 220;
  static int columns(double width) => width >= 680 ? 3 : width >= 440 ? 2 : 1;
  static double cardWidth(double width) => (width - (columns(width) - 1) * gap) / columns(width);
  static double cardHeight(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return (width < 214 ? 418.0 : 370.0) + (scale > 1 ? (scale - 1) * 220 : 0);
  }

  static double horizontalInset(double width) {
    final inset = EngiContent.insetFor(width);
    return ((width - EngiContent.maxWidth) / 2).clamp(inset, width / 2).toDouble();
  }
}

/// Shared geometry for the marketplace tabs.
abstract final class EngiMarketplaceMetrics {
  static const double gap = 14;
  static const double sidebarGap = 16;
  static double sidebarWidth(double width) => width >= 1050 ? 220 : 210;
  static int columns(double width) => width >= 900 ? 4 : width >= 660 ? 3 : width >= 440 ? 2 : 1;
  static double cardWidth(double width) => (width - (columns(width) - 1) * gap) / columns(width);
  static double cardHeight(BuildContext context, double width) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return (width < 214 ? 374.0 : 318.0) + (scale > 1 ? (scale - 1) * 220 : 0);
  }
}

class EngiBrowseAction extends StatelessWidget {
  const EngiBrowseAction({super.key, required this.label, required this.onPressed, this.useAccent = false});
  final String label;
  final VoidCallback onPressed;
  final bool useAccent;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return EngiHover(scale: 1.025, child: SizedBox(
      width: 192.0 + (scale > 1 ? (scale - 1) * 140 : 0.0),
      child: FilledButton.icon(
        onPressed: onPressed,
        style: FilledButton.styleFrom(backgroundColor: useAccent ? Theme.of(context).colorScheme.primaryContainer : EngiColors.accentDark,
          foregroundColor: useAccent ? Theme.of(context).colorScheme.onPrimaryContainer : Colors.white, minimumSize: const Size(0, 42),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
        icon: const Icon(Icons.add, size: 20), label: EngiText(label, textAlign: TextAlign.center)),
    ));
  }
}

class EngiBrowseTabItem {
  const EngiBrowseTabItem(this.label, this.icon, this.onTap);
  final String label;
  final IconData icon;
  final VoidCallback onTap;
}

class EngiBrowseTabs extends StatelessWidget {
  const EngiBrowseTabs({super.key, required this.items, required this.selectedIndex, this.compact = false, this.tight = false});
  final List<EngiBrowseTabItem> items;
  final int selectedIndex;
  final bool compact, tight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
      child: Align(alignment: AlignmentDirectional.centerStart, child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: items.length * (tight ? 132.0 : EngiBrowseMetrics.tabWidth)),
        child: Row(children: [
          for (var i = 0; i < items.length; i++) Expanded(child: Semantics(
            selected: i == selectedIndex, button: true, child: Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: items[i].onTap, child: AnimatedContainer(
                duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
                curve: Curves.easeOutCubic,
                constraints: BoxConstraints(minHeight: compact ? 42 : 48),
                padding: EdgeInsets.symmetric(horizontal: 6, vertical: compact ? 9 : 12),
                decoration: BoxDecoration(
                  color: i == selectedIndex && !compact ? EngiColors.accent.withValues(alpha: .10) : Colors.transparent,
                  border: Border(bottom: BorderSide(width: compact ? 2 : 3,
                    color: i == selectedIndex ? scheme.secondary : Colors.transparent))),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Icon(items[i].icon, size: 19, color: i == selectedIndex ? scheme.secondary : scheme.primary),
                  const SizedBox(width: 6),
                  Flexible(child: EngiText(items[i].label, maxLines: 1, overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: i == selectedIndex ? scheme.secondary : scheme.onSurface,
                      fontWeight: i == selectedIndex ? FontWeight.w800 : FontWeight.w500))),
                ]),
              )),
            ),
          )),
        ]),
      )),
    );
  }
}

class EngiBrowseSidebar extends StatelessWidget {
  const EngiBrowseSidebar({super.key, required this.title, required this.children, this.quiet = false});
  final String title;
  final List<Widget> children;
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: quiet ? Colors.transparent : scheme.surface, elevation: quiet ? 0 : 1,
      shadowColor: scheme.shadow.withValues(alpha: .12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg),
        side: BorderSide(color: quiet ? Colors.transparent : scheme.outlineVariant)),
      child: Padding(padding: EdgeInsets.all(quiet ? 4 : EngiBrowseMetrics.sidebarPadding),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: EngiText(title, style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w800, color: scheme.onSurface))),
            if (!quiet) Icon(Icons.grid_view, size: 18, color: scheme.onSurfaceVariant),
          ]),
          const SizedBox(height: 10),
          ...children,
        ]),
      ),
    );
  }
}

/// Shared vertical card frame; each domain supplies its own media, text and actions.
class EngiBrowseCard extends StatelessWidget {
  const EngiBrowseCard({super.key, this.cardKey, required this.media, required this.body,
    required this.footer, required this.onTap});
  final Key? cardKey;
  final Widget media, body, footer;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return EngiHover(scale: 1.008, lift: .008, shadow: true, scrollAware: true,
      child: Card(
        key: cardKey, margin: EdgeInsets.zero, elevation: theme.brightness == Brightness.dark ? 0 : 1,
        shadowColor: scheme.shadow.withValues(alpha: .10),
        surfaceTintColor: Colors.transparent,
        color: scheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiBrowseMetrics.cardRadius),
          side: BorderSide(color: scheme.outlineVariant.withValues(alpha: .75))),
        clipBehavior: Clip.antiAlias,
        child: InkWell(onTap: onTap, mouseCursor: SystemMouseCursors.click,
          child: LayoutBuilder(builder: (context, area) {
            final compact = area.hasBoundedHeight &&
                area.maxHeight < EngiBrowseMetrics.cardHeight(context, area.maxWidth) - 1;
            final photo = Padding(
              key: const ValueKey('browse-card-media'),
              padding: const EdgeInsets.fromLTRB(9, 9, 9, 0),
              child: DecoratedBox(
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outlineVariant.withValues(alpha: .65))),
                position: DecorationPosition.foreground,
                child: ClipRRect(borderRadius: BorderRadius.circular(10), child: media)),
            );
            final content = Padding(
              padding: EdgeInsets.fromLTRB(
                compact ? 11 : EngiBrowseMetrics.bodyPadding, compact ? 7 : 10,
                compact ? 11 : EngiBrowseMetrics.bodyPadding, compact ? 5 : 8),
              child: Column(
                mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (compact) body else Expanded(child: body),
                  Divider(height: compact ? 8 : 12),
                  footer,
                ],
              ),
            );
            // Home and related-product previews have shorter slots. Let the
            // photo fill the remaining space after the actual text/footer,
            // rather than subtracting the full browse-card content budget.
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (compact) Expanded(child: photo)
              else SizedBox(height: EngiBrowseMetrics.mediaHeight, child: photo),
              if (compact) content else Expanded(child: content),
            ]);
          }),
        ),
      ),
    );
  }

  static TextStyle? categoryStyle(BuildContext context) => Theme.of(context).textTheme.labelSmall?.copyWith(
    color: Theme.of(context).colorScheme.secondary, fontWeight: FontWeight.w700, letterSpacing: .3);

  static TextStyle? titleStyle(BuildContext context) => Theme.of(context).textTheme.titleSmall?.copyWith(
    fontWeight: FontWeight.w700);

  static Widget details(VoidCallback onTap, {bool showArrow = true}) => Builder(builder: (context) => TextButton(
    onPressed: onTap,
    style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.secondary,
      padding: const EdgeInsets.symmetric(horizontal: 6), minimumSize: const Size(0, 44),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    child: Row(mainAxisSize: MainAxisSize.min, children: [
      const EngiText('Details'),
      if (showArrow) ...[const SizedBox(width: 4), const Icon(Icons.arrow_outward, size: 17)],
    ])));
}

class EngiBrowseSelect<T> extends StatelessWidget {
  const EngiBrowseSelect({super.key, required this.label, required this.value,
    required this.items, required this.onChanged});
  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InputDecorator(
      decoration: InputDecoration(labelText: context.tr(label), isDense: true, enabled: onChanged != null,
        floatingLabelBehavior: FloatingLabelBehavior.always,
        constraints: const BoxConstraints(minHeight: 48),
        filled: true,
        fillColor: scheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12)),
      child: DropdownButtonHideUnderline(child: DropdownButton<T>(
        value: value, isExpanded: true, isDense: true, items: items, onChanged: onChanged,
      )),
    );
  }
}
