import 'package:flutter/material.dart';

class EngiFloatingMessenger extends StatelessWidget {
  const EngiFloatingMessenger({super.key, required this.child, required this.minimized,
    required this.expanded, required this.onMinimize, required this.onExpand, required this.onClose});
  final Widget child;
  final bool minimized, expanded;
  final VoidCallback onMinimize, onExpand, onClose;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final narrow = area.maxWidth < 760;
    final margin = narrow ? 8.0 : 20.0;
    final maxWidth = (area.maxWidth - margin * 2).clamp(0.0, double.infinity).toDouble();
    final maxHeight = (area.maxHeight - margin * 2).clamp(0.0, double.infinity).toDouble();
    final width = (expanded ? maxWidth.clamp(0.0, 1240.0) : maxWidth.clamp(0.0, 840.0)).toDouble();
    final bodyHeight = ((expanded ? maxHeight : maxHeight.clamp(0.0, 640.0)) - 52).clamp(0.0, double.infinity).toDouble();
    return Stack(children: [
      Positioned(right: margin, bottom: margin, width: width,
        child: Align(alignment: Alignment.bottomRight, child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            SizedBox(width: minimized ? width.clamp(0.0, 310.0).toDouble() : width, child: Material(
              elevation: 8, color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: const Radius.circular(16),
                  bottom: Radius.circular(minimized ? 16 : 0)),
                side: BorderSide(color: theme.colorScheme.outlineVariant)),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(height: 50, child: Row(children: [
                const SizedBox(width: 12),
                Icon(Icons.chat_bubble_outline, size: 19, color: theme.colorScheme.secondary),
                const SizedBox(width: 8),
                Expanded(child: Text('Messenger', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                IconButton(tooltip: minimized ? 'Restore messenger' : 'Minimize messenger',
                  onPressed: onMinimize, icon: Icon(minimized ? Icons.keyboard_arrow_up : Icons.remove)),
                if (!narrow && !minimized) IconButton(tooltip: expanded ? 'Restore window size' : 'Expand messenger',
                  onPressed: onExpand, icon: Icon(expanded ? Icons.fullscreen_exit : Icons.fullscreen)),
                IconButton(tooltip: 'Close messenger', onPressed: onClose, icon: const Icon(Icons.close)),
                const SizedBox(width: 4),
              ])),
            )),
            Visibility(visible: !minimized && bodyHeight >= 160, maintainState: true,
              child: TickerMode(enabled: !minimized && bodyHeight >= 160, child: ExcludeFocus(
                excluding: minimized || bodyHeight < 160, child: SizedBox(
                  width: width, height: bodyHeight.clamp(160.0, double.infinity).toDouble(), child: Material(
                    elevation: 8, color: theme.colorScheme.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                      side: BorderSide(color: theme.colorScheme.outlineVariant)),
                    child: child),
                )))),
          ],
        )),
      ),
    ]);
  });
}
