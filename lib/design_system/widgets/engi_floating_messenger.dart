import '../../l10n/engi_localization.dart';
import 'package:flutter/material.dart';

class EngiFloatingMessenger extends StatefulWidget {
  const EngiFloatingMessenger({super.key, required this.child, required this.minimized,
    required this.expanded, required this.onMinimize, required this.onExpand, required this.onClose});
  final Widget child;
  final bool minimized, expanded;
  final VoidCallback onMinimize, onExpand, onClose;

  @override
  State<EngiFloatingMessenger> createState() => _EngiFloatingMessengerState();
}

class _EngiFloatingMessengerState extends State<EngiFloatingMessenger> with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
  bool _started = false, _closing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      if (MediaQuery.disableAnimationsOf(context)) { _motion.value = 1; } else { _motion.forward(); }
    }
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    FocusManager.instance.primaryFocus?.unfocus();
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _motion.reverse().orCancel.catchError((Object _) {});
    }
    if (mounted) widget.onClose();
  }

  @override
  void dispose() { _motion.dispose(); super.dispose(); }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final narrow = area.maxWidth < 760;
    final margin = narrow ? 8.0 : 20.0;
    final maxWidth = (area.maxWidth - margin * 2).clamp(0.0, double.infinity).toDouble();
    final maxHeight = (area.maxHeight - margin * 2).clamp(0.0, double.infinity).toDouble();
    final width = (widget.expanded ? maxWidth.clamp(0.0, 1240.0) : maxWidth.clamp(0.0, 680.0)).toDouble();
    final bodyHeight = ((widget.expanded ? maxHeight : maxHeight.clamp(0.0, 520.0)) - 52).clamp(0.0, double.infinity).toDouble();
    return Stack(children: [
      PositionedDirectional(end: margin, bottom: margin, width: width,
        child: FadeTransition(opacity: _motion, child: SlideTransition(
          position: Tween(begin: const Offset(0, .025), end: Offset.zero).animate(_motion),
          child: Align(alignment: AlignmentDirectional.bottomEnd, child: Column(
          mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.end, children: [
            SizedBox(key: const ValueKey('messenger-titlebar'),
              width: widget.minimized ? width.clamp(0.0, 310.0).toDouble() : width, child: Material(
              elevation: 8, color: theme.colorScheme.surface,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.vertical(top: const Radius.circular(16),
                  bottom: Radius.circular(widget.minimized ? 16 : 0)),
                side: BorderSide(color: theme.colorScheme.outlineVariant)),
              clipBehavior: Clip.antiAlias,
              child: SizedBox(height: 50, child: Row(children: [
                const SizedBox(width: 12),
                Icon(Icons.chat_bubble_outline, size: 19, color: theme.colorScheme.secondary),
                const SizedBox(width: 8),
                Expanded(child: EngiText('Messenger', maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                IconButton(tooltip: widget.minimized ? 'Restore messenger' : 'Minimize messenger',
                  onPressed: widget.onMinimize, icon: Icon(widget.minimized ? Icons.keyboard_arrow_up : Icons.remove)),
                if (!narrow && !widget.minimized) IconButton(tooltip: widget.expanded ? 'Restore window size' : 'Expand messenger',
                  onPressed: widget.onExpand, icon: Icon(widget.expanded ? Icons.fullscreen_exit : Icons.fullscreen)),
                IconButton(tooltip: 'Close messenger', onPressed: _close, icon: const Icon(Icons.close)),
                const SizedBox(width: 4),
              ])),
            )),
            Visibility(visible: !widget.minimized && bodyHeight >= 240, maintainState: true,
              child: TickerMode(enabled: !widget.minimized && bodyHeight >= 240, child: ExcludeFocus(
                excluding: widget.minimized || bodyHeight < 240, child: SizedBox(
                  width: width, height: bodyHeight < 240 ? 300 : bodyHeight, child: Material(
                    elevation: 8, color: theme.colorScheme.surface,
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                      side: BorderSide(color: theme.colorScheme.outlineVariant)),
                    child: widget.child),
                )))),
          ],
        )))),
      ),
    ]);
  });
}
