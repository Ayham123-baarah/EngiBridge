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
    final wide = area.maxWidth >= 680;
    final content = Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
      const Text('ENGIBRIDGE  /  PROJECT WORKSPACE', style: TextStyle(color: EngiColors.canvas,
        fontSize: 10, letterSpacing: 1.2, fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      Text('Hardware Projects', style: Theme.of(context).textTheme.headlineMedium?.copyWith(
        fontFamily: 'EngiSerif', fontSize: wide ? 32 : 25, color: EngiColors.surface, fontWeight: FontWeight.w700)),
      const SizedBox(height: 6),
      const Text('Discover real engineering builds and share what you create.',
        style: TextStyle(color: EngiColors.canvas, height: 1.4)),
      const SizedBox(height: 14),
      EngiHover(scale: 1.025, child: FilledButton.icon(onPressed: onCreate, style: FilledButton.styleFrom(
        backgroundColor: EngiColors.accent, foregroundColor: EngiColors.accentInk),
        icon: const Icon(Icons.add_circle_outline, size: 19), label: const Text('Publish a project'))),
    ]);

    // The banner fills the available width; text and artwork occupy distinct
    // layout slots, rather than positioning art against a shrink-wrapped Stack.
    return SizedBox(
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(EngiRadius.lg),
        child: DecoratedBox(
          decoration: const BoxDecoration(gradient: LinearGradient(
            colors: [EngiColors.primary, Color(0xFF744430)])),
          child: Padding(
            padding: EdgeInsets.all(wide ? 22 : 16),
            child: wide
              ? Row(children: [
                Expanded(child: content),
                const SizedBox(width: 24),
                SizedBox(
                  key: const ValueKey('hardware-hero-artwork'),
                  width: area.maxWidth * .36,
                  height: 145,
                  child: const Center(child: AspectRatio(aspectRatio: 360 / 170,
                    child: ExcludeSemantics(child: CustomPaint(painter: HardwareBlueprintPainter())))),
                ),
              ])
              : content,
          ),
        ),
      ),
    );
  });
}

class HardwareProjectsTabs extends StatelessWidget {
  const HardwareProjectsTabs({super.key, required this.mine, required this.onChanged});
  final bool mine;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200);
    Widget tab(bool value, String text, IconData icon) => Expanded(child: Semantics(
      selected: mine == value, button: true,
      child: Material(color: Colors.transparent, child: InkWell(
        borderRadius: BorderRadius.circular(8), onTap: () => onChanged(value),
        child: AnimatedContainer(duration: duration, curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          decoration: BoxDecoration(
            color: mine == value ? scheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(8)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 18, color: mine == value ? scheme.onPrimary : scheme.onSurfaceVariant),
            const SizedBox(width: 6),
            Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700,
                color: mine == value ? scheme.onPrimary : scheme.onSurfaceVariant))),
          ])),
      )),
    ));
    return Align(alignment: Alignment.centerLeft, child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 410),
      child: Container(padding: const EdgeInsets.all(4), decoration: BoxDecoration(
        color: scheme.surface, border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(12)),
        child: Row(children: [tab(false, 'Explore projects', Icons.explore_outlined),
          tab(true, 'My projects', Icons.folder_open_outlined)])),
    ));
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
            color: selected ? EngiColors.accent.withValues(alpha: .14) : scheme.surface,
            borderRadius: BorderRadius.circular(EngiRadius.md),
            border: Border.all(color: selected ? EngiColors.accentDark : scheme.outlineVariant, width: selected ? 1.5 : 1)),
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
    final scheme = Theme.of(context).colorScheme;
    return Card(margin: EdgeInsets.zero, child: Padding(padding: const EdgeInsets.all(20),
      child: LayoutBuilder(builder: (context, area) {
        final artwork = Container(width: 94, height: 94, decoration: BoxDecoration(
          color: EngiColors.accent.withValues(alpha: .12), borderRadius: BorderRadius.circular(22)),
          child: Icon(filtered ? Icons.search_off : mine ? Icons.folder_open_outlined : Icons.developer_board_outlined,
            color: scheme.primary, size: 45));
        final content = Column(crossAxisAlignment: area.maxWidth >= 520 ? CrossAxisAlignment.start : CrossAxisAlignment.center,
          mainAxisSize: MainAxisSize.min, children: [
            Text(filtered ? 'No matching projects' : mine ? 'No projects yet' : 'No published projects yet',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
              textAlign: area.maxWidth >= 520 ? TextAlign.start : TextAlign.center),
            const SizedBox(height: 6),
            Text(filtered ? 'Try another search or clear the filters.'
              : mine ? 'Start a private draft and build your project portfolio.'
              : 'Approved hardware projects will appear here. Be among the first to share your work.',
              textAlign: area.maxWidth >= 520 ? TextAlign.start : TextAlign.center),
            const SizedBox(height: 10),
            OutlinedButton.icon(onPressed: filtered ? onReset : onCreate,
              icon: Icon(filtered ? Icons.filter_alt_off_outlined : Icons.add, size: 17),
              label: Text(filtered ? 'Clear filters' : 'Start a project')),
          ]);
        return area.maxWidth >= 520
          ? Row(children: [artwork, const SizedBox(width: 22), Expanded(child: content)])
          : Column(children: [artwork, const SizedBox(height: 12), content]);
      })));
  }
}
