import 'package:flutter/material.dart';
import '../design_tokens.dart';
import 'engi_hover.dart';

IconData hardwareFieldIcon(String? name) {
  final n = name?.toLowerCase() ?? '';
  if (name == null) return Icons.grid_view_rounded;
  if (n.contains('embedded')) return Icons.memory;
  if (n.contains('robot')) return Icons.precision_manufacturing_outlined;
  if (n.contains('iot')) return Icons.sensors;
  if (n.contains('fpga')) return Icons.developer_board_outlined;
  if (n.contains('pcb')) return Icons.electrical_services_outlined;
  if (n.contains('power')) return Icons.bolt;
  if (n.contains('mechanical')) return Icons.settings_outlined;
  if (n.contains('biomedical')) return Icons.monitor_heart_outlined;
  if (n.contains('ai')) return Icons.psychology_outlined;
  return Icons.build_outlined;
}

/// Decorative original PCB line art, no remote assets or fake project data.
class HardwareBlueprintPainter extends CustomPainter {
  const HardwareBlueprintPainter();
  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final sx = size.width / 360, sy = size.height / 170;
    canvas.scale(sx, sy);
    final grid = Paint()..color = EngiColors.canvas.withValues(alpha: .055)..strokeWidth = .7;
    for (double x = 0; x <= 360; x += 16) {
      canvas.drawLine(Offset(x, 0), Offset(x, 170), grid);
    }
    for (double y = 0; y <= 170; y += 16) {
      canvas.drawLine(Offset(0, y), Offset(360, y), grid);
    }
    final trace = Paint()..color = EngiColors.canvas.withValues(alpha: .35)
      ..strokeWidth = 1.25..style = PaintingStyle.stroke..strokeJoin = StrokeJoin.round;
    final teal = Paint()..color = EngiColors.accent.withValues(alpha: .85)
      ..strokeWidth = 1.6..style = PaintingStyle.stroke;
    final board = RRect.fromRectAndRadius(const Rect.fromLTWH(91, 18, 178, 132), const Radius.circular(11));
    canvas.drawRRect(board, Paint()..color = EngiColors.accent.withValues(alpha: .09));
    canvas.drawRRect(board, trace);
    final chip = RRect.fromRectAndRadius(const Rect.fromLTWH(147, 52, 66, 66), const Radius.circular(5));
    canvas.drawRRect(chip, Paint()..color = EngiColors.primary);
    canvas.drawRRect(chip, teal);
    canvas.drawRect(const Rect.fromLTWH(160, 65, 40, 40), trace);
    for (int i = 0; i < 5; i++) {
      final p = 60.0 + i * 12;
      final x = 155.0 + i * 12;
      final left = 111.0 - i * 12;
      final right = 249.0 + i * 12;
      canvas.drawPath(Path()..moveTo(147, p)..lineTo(132, p)..lineTo(left, 27 + i * 27.0)
        ..lineTo(18, 27 + i * 27.0), i.isEven ? teal : trace);
      canvas.drawPath(Path()..moveTo(213, p)..lineTo(228, p)..lineTo(right, 27 + i * 27.0)
        ..lineTo(342, 27 + i * 27.0), i.isEven ? trace : teal);
      canvas.drawLine(Offset(x, 52), Offset(x, 43), trace);
      canvas.drawLine(Offset(x, 118), Offset(x, 127), trace);
      canvas.drawCircle(Offset(18, 27 + i * 27.0), 3, teal);
      canvas.drawCircle(Offset(342, 27 + i * 27.0), 3, trace);
    }
    for (final point in [const Offset(104, 31), const Offset(256, 31), const Offset(104, 137), const Offset(256, 137)]) {
      canvas.drawCircle(point, 4, trace);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant HardwareBlueprintPainter oldDelegate) => false;
}

class HardwareProjectsHero extends StatelessWidget {
  const HardwareProjectsHero({super.key, required this.onCreate});
  final VoidCallback onCreate;
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final heading = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('ENGINEERING COMMUNITY', style: theme.textTheme.labelSmall?.copyWith(
        color: EngiColors.accentDark, letterSpacing: 1.6, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      Text('Hardware Projects', style: theme.textTheme.headlineMedium?.copyWith(
        fontFamily: 'EngiSerif', fontSize: area.maxWidth >= 680 ? 38 : 28,
        letterSpacing: -.7, fontWeight: FontWeight.w700)),
      const SizedBox(height: 5),
      Text('Real builds. Shared knowledge. Better engineering.',
        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
    ]);
    final action = EngiHover(scale: 1.025, child: FilledButton.icon(
      onPressed: onCreate, style: FilledButton.styleFrom(
        backgroundColor: EngiColors.accentDark, foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16)),
      icon: const Icon(Icons.add, size: 20), label: const Text('Publish a project')));
    return SizedBox(width: double.infinity, child: area.maxWidth >= 680
      ? Row(children: [Expanded(child: heading), const SizedBox(width: 24), action])
      : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        heading, const SizedBox(height: 14), action,
      ]));
  });
}

class HardwareProjectsTabs extends StatelessWidget {
  const HardwareProjectsTabs({super.key, required this.mine, required this.onChanged});
  final bool mine;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tab(bool value, String text, IconData icon) => Expanded(child: Semantics(
      selected: mine == value, button: true, child: Material(color: Colors.transparent,
        child: InkWell(onTap: () => onChanged(value), child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 13),
          decoration: BoxDecoration(border: Border(bottom: BorderSide(
            color: mine == value ? EngiColors.accentDark : Colors.transparent, width: 3))),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 19, color: scheme.primary), const SizedBox(width: 6),
            Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: mine == value ? FontWeight.w800 : FontWeight.w500))),
          ]))))));
    return DecoratedBox(decoration: BoxDecoration(border: Border(
      bottom: BorderSide(color: scheme.outlineVariant))),
      child: Align(alignment: Alignment.centerLeft, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400),
        child: Row(children: [tab(false, 'Explore projects', Icons.explore_outlined),
          tab(true, 'My projects', Icons.folder_open_outlined)]))));
  }
}

class HardwareFieldTile extends StatelessWidget {
  const HardwareFieldTile({super.key, required this.label, required this.icon,
    required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(selected: selected, button: true, child: EngiHover(scale: 1.02,
      child: Material(color: Colors.transparent, child: InkWell(
        onTap: onTap, borderRadius: BorderRadius.circular(EngiRadius.md),
        child: AnimatedContainer(duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? EngiColors.accent.withValues(alpha: .14) : Colors.transparent,
            borderRadius: BorderRadius.circular(EngiRadius.md),
            border: Border.all(color: selected ? EngiColors.accentDark : Colors.transparent)),
          child: Row(children: [
            Icon(icon, size: 21, color: selected ? EngiColors.accentDark : scheme.primary),
            const SizedBox(width: 8),
            Expanded(child: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, height: 1.15, fontWeight: selected ? FontWeight.w800 : FontWeight.w500))),
          ])),
      )),
    ));
  }
}

class HardwareProjectsEmpty extends StatelessWidget {
  const HardwareProjectsEmpty({super.key, required this.mine, required this.filtered,
    required this.onCreate, required this.onReset});
  final bool mine, filtered;
  final VoidCallback onCreate, onReset;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final artwork = !mine && !filtered;
    return Container(width: double.infinity, clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (artwork) SizedBox(height: 185, child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/brand/workbench.webp', fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const ColoredBox(color: EngiColors.primary)),
          const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
            begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Colors.transparent, Color(0xB8332219)]))),
          const Positioned(left: 20, bottom: 18, right: 20, child: Text('FROM IDEA TO PROTOTYPE',
            style: TextStyle(color: Colors.white, fontSize: 11, letterSpacing: 1.6, fontWeight: FontWeight.w700))),
        ])),
        Padding(padding: const EdgeInsets.all(24), child: Column(children: [
          if (!artwork) ...[
            Icon(filtered ? Icons.search_off : Icons.folder_open_outlined, color: scheme.primary, size: 40),
            const SizedBox(height: 12),
          ],
          Text(filtered ? 'No matching projects' : mine ? 'No projects yet' : 'No published projects yet',
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
          const SizedBox(height: 8),
          Text(filtered ? 'Try another search or clear the filters.'
            : mine ? 'Start a private draft and build your portfolio.'
            : 'Be the first to share a real hardware build with the community.',
            textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
          const SizedBox(height: 16),
          OutlinedButton.icon(onPressed: filtered ? onReset : onCreate,
            icon: Icon(filtered ? Icons.filter_alt_off_outlined : Icons.add, size: 18),
            label: Text(filtered ? 'Clear filters' : 'Start a project')),
        ])),
      ]));
  }
}
