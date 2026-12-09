import 'package:flutter/material.dart';

/// Retains only visited browse pages. Live/account routes may opt out so their
/// existing lifecycle and authentication behaviour remain unchanged.
class EngiWorkspaceStack extends StatefulWidget {
  const EngiWorkspaceStack({super.key, required this.index,
    required this.pageCount, required this.retainedIndices, required this.pageBuilder});

  final int index;
  final int pageCount;
  final Set<int> retainedIndices;
  final Widget Function(int index) pageBuilder;

  @override
  State<EngiWorkspaceStack> createState() => _EngiWorkspaceStackState();
}

class _EngiWorkspaceStackState extends State<EngiWorkspaceStack> {
  final _visited = <int>{};

  @override
  Widget build(BuildContext context) {
    if (widget.retainedIndices.contains(widget.index)) {
      _visited.add(widget.index);
    }
    return IndexedStack(index: widget.index, sizing: StackFit.expand, children: [
      for (var i = 0; i < widget.pageCount; i++)
        TickerMode(key: ValueKey(i), enabled: i == widget.index,
          child: ExcludeFocus(excluding: i != widget.index,
            child: i == widget.index || _visited.contains(i) && widget.retainedIndices.contains(i)
              ? widget.pageBuilder(i) : const SizedBox.shrink())),
    ]);
  }
}
