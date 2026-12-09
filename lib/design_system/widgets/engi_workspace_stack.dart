import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

/// Keeps visited browse pages mounted, but only lays out and paints the active
/// page. Live/account routes can opt out of retention.
class EngiWorkspaceStack extends StatefulWidget {
  const EngiWorkspaceStack({
    super.key,
    required this.index,
    required this.pageCount,
    required this.retainedIndices,
    required this.pageBuilder,
  });

  final int index;
  final int pageCount;
  final Set<int> retainedIndices;
  final Widget Function(int index) pageBuilder;

  @override
  State<EngiWorkspaceStack> createState() => _EngiWorkspaceStackState();
}

class _EngiWorkspaceStackState extends State<EngiWorkspaceStack> {
  final _visited = <int>{};
  final _parked = <int, Widget>{};

  Widget _child(int i) {
    if (i == widget.index) {
      _parked.remove(i);
      return widget.pageBuilder(i);
    }
    if (_visited.contains(i) && widget.retainedIndices.contains(i)) {
      // Deliver the inactive configuration once, not on every unrelated shell
      // rebuild. The latest configuration is supplied when the page is active.
      return _parked.putIfAbsent(i, () => widget.pageBuilder(i));
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    _visited.removeWhere((i) => i >= widget.pageCount ||
        !widget.retainedIndices.contains(i));
    _parked.removeWhere((i, _) => !_visited.contains(i));
    if (widget.retainedIndices.contains(widget.index)) {
      _visited.add(widget.index);
    }
    return _ActiveWorkspaceLayout(
      index: widget.index,
      children: [
        for (var i = 0; i < widget.pageCount; i++)
          TickerMode(
            key: ValueKey(i),
            enabled: i == widget.index,
            child: ExcludeFocus(
              excluding: i != widget.index,
              child: _child(i),
            ),
          ),
      ],
    );
  }
}

/// Same paint, hit-test and semantics behaviour as an IndexedStack, without
/// laying out all its hidden pages whenever the workspace changes size.
class _ActiveWorkspaceLayout extends MultiChildRenderObjectWidget {
  const _ActiveWorkspaceLayout({
    required this.index,
    required super.children,
  });

  final int index;

  @override
  RenderIndexedStack createRenderObject(BuildContext context) =>
      _RenderActiveWorkspace(index);

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderIndexedStack renderObject,
  ) {
    renderObject.index = index;
  }

  @override
  MultiChildRenderObjectElement createElement() =>
      _ActiveWorkspaceElement(this);
}

class _ActiveWorkspaceElement extends MultiChildRenderObjectElement {
  _ActiveWorkspaceElement(_ActiveWorkspaceLayout super.widget);

  @override
  void debugVisitOnstageChildren(ElementVisitor visitor) {
    final index = (widget as _ActiveWorkspaceLayout).index;
    if (index >= 0 && index < children.length) {
      visitor(children.elementAt(index));
    }
  }
}

class _RenderActiveWorkspace extends RenderIndexedStack {
  _RenderActiveWorkspace(int index)
      : super(index: index, fit: StackFit.expand, alignment: Alignment.topLeft);

  @override
  Size computeDryLayout(BoxConstraints constraints) =>
      constraints.biggest.isFinite
          ? constraints.biggest
          : super.computeDryLayout(constraints);

  @override
  void performLayout() {
    if (!constraints.biggest.isFinite) {
      super.performLayout();
      return;
    }
    size = constraints.biggest;
    final selected = index;
    if (selected == null) return;
    RenderBox? child = firstChild;
    for (var i = 0; i < selected && child != null; i++) {
      child = childAfter(child);
    }
    if (child != null) {
      child.layout(BoxConstraints.tight(size));
      (child.parentData! as StackParentData).offset = Offset.zero;
    }
  }
}
