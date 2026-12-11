import 'package:flutter/material.dart';
import '../design_tokens.dart';
import 'engi_browse_layout.dart';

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
  const HardwareProjectsHero({super.key, required this.onCreate, this.compact = false});
  final VoidCallback onCreate;
  final bool compact;
  @override
  Widget build(BuildContext context) => EngiBrowseHeading(
    compact: compact, eyebrow: compact ? '' : 'ENGINEERING COMMUNITY', title: 'Hardware Projects',
    subtitle: 'Real builds. Shared knowledge. Better engineering.',
    actions: EngiBrowseAction(label: 'Publish a project', onPressed: onCreate, useAccent: compact),
  );
}

class HardwareProjectsTabs extends StatelessWidget {
  const HardwareProjectsTabs({super.key, required this.mine, required this.onChanged, this.saved = false, this.onSaved, this.compact = false});
  final bool mine;
  final ValueChanged<bool> onChanged;
  final bool saved, compact;
  final VoidCallback? onSaved;
  @override
  Widget build(BuildContext context) => EngiBrowseTabs(
    compact: compact, tight: compact,
    selectedIndex: saved ? 2 : mine ? 1 : 0,
    items: [
      EngiBrowseTabItem(compact ? 'Explore' : 'Explore projects', Icons.explore_outlined, () => onChanged(false)),
      EngiBrowseTabItem('My projects', Icons.folder_open_outlined, () => onChanged(true)),
      if (onSaved != null) EngiBrowseTabItem(compact ? 'Saved' : 'Saved projects', Icons.bookmark_border, onSaved!),
    ],
  );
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
