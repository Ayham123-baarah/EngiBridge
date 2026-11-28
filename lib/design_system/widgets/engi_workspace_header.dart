import 'package:flutter/material.dart';
import '../design_tokens.dart';

/// Shared search and identity header. It sits outside the page scroll viewport.
class EngiWorkspaceHeader extends StatelessWidget {
  const EngiWorkspaceHeader({super.key, required this.controller,
    required this.onSubmitted, this.onChanged, this.onClear, this.displayName,
    this.hint = 'Search components...', this.showWelcome = true});

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final String? displayName;
  final String hint;
  final bool showWelcome;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final wide = showWelcome && area.maxWidth >= 660;
    final inset = EngiContent.insetFor(area.maxWidth);
    final name = displayName?.trim() ?? '';
    final firstName = name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
    final search = TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      decoration: InputDecoration(
        isDense: true, hintText: hint,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: ListenableBuilder(listenable: controller, builder: (context, _) {
          final canClear = onClear != null && controller.text.isNotEmpty;
          return IconButton(
            tooltip: canClear ? 'Clear search' : 'Search marketplace',
            onPressed: canClear ? onClear : () => onSubmitted(controller.text),
            icon: Icon(canClear ? Icons.close : Icons.arrow_forward, size: 18),
          );
        }),
      ),
    );
    return Container(
      padding: EdgeInsets.symmetric(horizontal: inset, vertical: 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: EngiColors.border))),
      child: Center(heightFactor: 1, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: EngiContent.maxWidth),
        child: wide ? Row(children: [
          Flexible(flex: 3, child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620), child: search)),
          const Spacer(),
          Expanded(flex: 2, child: Column(
            crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min,
            children: [
              Text(firstName.isEmpty ? 'Welcome' : 'Welcome, $firstName',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              Text('Engineering workspace', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall),
            ],
          )),
        ]) : search,
      )),
    );
  });
}
