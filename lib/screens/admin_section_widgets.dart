import 'package:flutter/material.dart';
import '../l10n/engi_localization.dart';

Color adminAccent(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? Theme.of(context).colorScheme.secondary : const Color(0xFF087D78);
Color adminBorder(BuildContext context) => Theme.of(context).brightness == Brightness.dark
    ? Theme.of(context).colorScheme.outlineVariant : const Color(0xFFDDC5A8);
TextStyle adminHeading(BuildContext context, double size) => TextStyle(
  fontFamily: 'EngiSerif', fontSize: size, fontWeight: FontWeight.w700,
  color: Theme.of(context).brightness == Brightness.dark
      ? Theme.of(context).colorScheme.onSurface : const Color(0xFF472417),
);

class AdminSurface extends StatelessWidget {
  const AdminSurface({super.key, required this.child, this.padding = const EdgeInsets.all(16), this.onTap});
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Card(
      margin: EdgeInsets.zero, elevation: dark ? 0 : 4,
      color: dark ? Theme.of(context).colorScheme.surface : const Color(0xFFFFF8ED),
      shadowColor: const Color(0xFF754520).withValues(alpha: .22),
      surfaceTintColor: Colors.transparent, clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15), side: BorderSide(color: adminBorder(context))),
      child: Ink(
        decoration: dark ? null : const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFFFFF8ED), Color(0xFFF5E8D6)],
        )),
        child: onTap == null ? Padding(padding: padding, child: child)
            : InkWell(onTap: onTap, child: Padding(padding: padding, child: child)),
      ),
    );
  }
}

class AdminStat {
  const AdminStat(this.label, this.value, this.icon, {this.onTap, this.color});
  final String label;
  final int? value;
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
}

class AdminStats extends StatelessWidget {
  const AdminStats({super.key, required this.items});
  final List<AdminStat> items;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final preferred = area.maxWidth >= 960 ? 4 : area.maxWidth >= 440 ? 2 : 1;
    final columns = items.isEmpty ? 1 : items.length < preferred ? items.length : preferred;
    final width = (area.maxWidth - (columns - 1) * 12) / columns;
    return Wrap(spacing: 12, runSpacing: 12, children: [
      for (final item in items) SizedBox(width: width, child: AdminSurface(
        onTap: item.onTap, padding: const EdgeInsets.all(13),
        child: Row(children: [
          Container(width: 44, height: 44, decoration: BoxDecoration(
            color: (item.color ?? adminAccent(context)).withValues(alpha: .12),
            borderRadius: BorderRadius.circular(12)),
            child: Icon(item.icon, size: 24, color: item.color ?? adminAccent(context))),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            EngiText(item.label, style: Theme.of(context).textTheme.bodySmall, maxLines: 2),
            Text(item.value?.toString() ?? '—', style: adminHeading(context, 28)),
          ])),
          if (item.onTap != null) Icon(Icons.chevron_right, size: 17, color: adminAccent(context)),
        ]),
      )),
    ]);
  });
}

class AdminSection extends StatelessWidget {
  const AdminSection({super.key, required this.title, required this.description, required this.children, this.count, this.action});
  final String title, description;
  final List<Widget> children;
  final int? count;
  final Widget? action;
  @override
  Widget build(BuildContext context) => AdminSurface(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
    Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 12, runSpacing: 10, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        EngiText(title, style: adminHeading(context, 23)),
        EngiText(description, style: Theme.of(context).textTheme.bodySmall),
      ]),
      if (count != null || action != null) Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (count != null) AdminTag(label: '$count ${context.tr('results')}'),
        ?action,
      ]),
    ]),
    const SizedBox(height: 16),
    ...children,
  ]));
}

class AdminTag extends StatelessWidget {
  const AdminTag({super.key, required this.label, this.color});
  final String label;
  final Color? color;
  @override
  Widget build(BuildContext context) {
    final tone = color ?? adminAccent(context);
    return DecoratedBox(decoration: BoxDecoration(color: tone.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: EngiText(label, style: TextStyle(color: tone, fontSize: 12, fontWeight: FontWeight.w700))));
  }
}

class AdminEmpty extends StatelessWidget {
  const AdminEmpty({super.key, required this.title, required this.description, this.icon = Icons.inbox_outlined});
  final String title, description;
  final IconData icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 16),
    child: Column(children: [
      Container(width: 60, height: 60, decoration: BoxDecoration(
        color: adminAccent(context).withValues(alpha: .10), borderRadius: BorderRadius.circular(16)),
        child: Icon(icon, size: 30, color: adminAccent(context))),
      const SizedBox(height: 12),
      EngiText(title, style: adminHeading(context, 19), textAlign: TextAlign.center),
      const SizedBox(height: 6),
      EngiText(description, style: Theme.of(context).textTheme.bodySmall, textAlign: TextAlign.center),
    ]),
  );
}

class AdminFilter extends StatelessWidget {
  const AdminFilter({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(border: Border.all(color: adminBorder(context)), borderRadius: BorderRadius.circular(9)),
    child: DropdownButtonHideUnderline(child: child),
  );
}
