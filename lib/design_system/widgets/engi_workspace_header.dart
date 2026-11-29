import 'package:flutter/material.dart';
import '../design_tokens.dart';

/// Shared search and identity header. It sits outside the page scroll viewport.
class EngiWorkspaceHeader extends StatefulWidget {
  const EngiWorkspaceHeader({super.key, required this.controller,
    required this.onSubmitted, this.onChanged, this.onClear, this.displayName,
    this.hint = 'Search components...', this.showWelcome = true,
    this.suggestions, this.recentSearches = const []});

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final String? displayName;
  final String hint;
  final bool showWelcome;
  final List<String> Function(String)? suggestions;
  final List<String> recentSearches;

  @override
  State<EngiWorkspaceHeader> createState() => _EngiWorkspaceHeaderState();
}

class _EngiWorkspaceHeaderState extends State<EngiWorkspaceHeader> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final wide = widget.showWelcome && area.maxWidth >= 660;
    final inset = EngiContent.insetFor(area.maxWidth);
    final name = widget.displayName?.trim() ?? '';
    final firstName = name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
    Widget field(VoidCallback submit) => TextField(
      controller: widget.controller,
      focusNode: _focus,
      textInputAction: TextInputAction.search,
      onChanged: widget.onChanged,
      onSubmitted: (_) => submit(),
      decoration: InputDecoration(
        isDense: true, hintText: widget.hint,
        prefixIcon: const Icon(Icons.search, size: 20),
        suffixIcon: ListenableBuilder(listenable: widget.controller, builder: (context, _) {
          final canClear = widget.onClear != null && widget.controller.text.isNotEmpty;
          return Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.recentSearches.isNotEmpty && widget.controller.text.isEmpty)
              PopupMenuButton<String>(
                tooltip: 'Recent searches',
                icon: const Icon(Icons.history, size: 18),
                onSelected: (value) {
                  widget.controller.text = value;
                  widget.onSubmitted(value);
                },
                itemBuilder: (_) => [
                  for (final value in widget.recentSearches)
                    PopupMenuItem(value: value, child: Text(value, overflow: TextOverflow.ellipsis)),
                ],
              ),
            IconButton(
              tooltip: canClear ? 'Clear search' : 'Search marketplace',
              onPressed: canClear ? widget.onClear : () => widget.onSubmitted(widget.controller.text),
              icon: Icon(canClear ? Icons.close : Icons.arrow_forward, size: 18),
            ),
          ]);
        }),
      ),
    );
    final search = widget.suggestions == null
      ? field(() => widget.onSubmitted(widget.controller.text))
      : LayoutBuilder(builder: (context, fieldArea) => RawAutocomplete<String>(
        textEditingController: widget.controller,
        focusNode: _focus,
        optionsBuilder: (value) => widget.suggestions!(value.text),
        onSelected: widget.onSubmitted,
        fieldViewBuilder: (context, controller, focus, submit) => field(() {
          final hasOptions = widget.suggestions!(controller.text).isNotEmpty;
          if (hasOptions) {
            submit();
          } else {
            widget.onSubmitted(controller.text);
          }
        }),
        optionsViewBuilder: (context, select, options) => Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4, color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(10), clipBehavior: Clip.antiAlias,
            child: SizedBox(width: fieldArea.maxWidth,
              child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 280),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 4), children: [
                  for (final (index, option) in options.indexed)
                    Builder(builder: (context) => ListTile(
                      dense: true, selected: AutocompleteHighlightedOption.of(context) == index,
                      leading: const Icon(Icons.search, size: 18),
                      title: Text(option, maxLines: 2, overflow: TextOverflow.ellipsis),
                      onTap: () => select(option),
                    )),
                ]))),
          ),
        ),
      ));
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
