import '../../l10n/engi_localization.dart';
import 'package:flutter/material.dart';
import '../design_tokens.dart';
import '../../utils/marketplace_search.dart';
import 'engi_product_card.dart';

class EngiSearchSuggestion {
  const EngiSearchSuggestion({required this.id, required this.name,
    required this.price, this.imageUrl, this.supplier = ''});
  final String id;
  final String name;
  final String price;
  final String? imageUrl;
  final String supplier;

  @override
  bool operator ==(Object other) => other is EngiSearchSuggestion && other.id == id;
  @override
  int get hashCode => id.hashCode;
}

/// Shared search and identity header. It sits outside the page scroll viewport.
class EngiWorkspaceHeader extends StatefulWidget {
  const EngiWorkspaceHeader({super.key, required this.controller,
    required this.onSubmitted, this.onChanged, this.onClear, this.displayName,
    this.hint = 'Search components...', this.showWelcome = true,
    this.searchTooltip = 'Search marketplace', this.maxLength, this.scopeLabel,
    this.suggestions, this.onSuggestionSelected, this.recentSearches = const [], this.inline = false, this.focusNode, this.shellField = false});

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onClear;
  final String? displayName;
  final String hint;
  final bool showWelcome;
  final String searchTooltip;
  final int? maxLength;
  final String? scopeLabel;
  final bool inline, shellField;
  final FocusNode? focusNode;
  final List<EngiSearchSuggestion> Function(String)? suggestions;
  final ValueChanged<EngiSearchSuggestion>? onSuggestionSelected;
  final List<String> recentSearches;

  @override
  State<EngiWorkspaceHeader> createState() => _EngiWorkspaceHeaderState();
}

class _EngiWorkspaceHeaderState extends State<EngiWorkspaceHeader> {
  final _localFocus = FocusNode();
  FocusNode get _focus => widget.focusNode ?? _localFocus;

  @override
  void dispose() {
    _localFocus.dispose();
    super.dispose();
  }

  Widget _highlight(String name, String query) {
    final terms = marketplaceSearchWords(query);
    if (terms.isEmpty) return Text(name, maxLines: 2, overflow: TextOverflow.ellipsis);
    final pattern = RegExp(terms.map(RegExp.escape).join('|'), caseSensitive: false);
    final spans = <TextSpan>[];
    var offset = 0;
    for (final match in pattern.allMatches(name)) {
      if (match.start > offset) spans.add(TextSpan(text: name.substring(offset, match.start)));
      spans.add(TextSpan(text: match.group(0), style: const TextStyle(fontWeight: FontWeight.w800)));
      offset = match.end;
    }
    if (offset < name.length) spans.add(TextSpan(text: name.substring(offset)));
    return Text.rich(TextSpan(children: spans), maxLines: 2, overflow: TextOverflow.ellipsis);
  }

  Widget _thumbnail(EngiSearchSuggestion option) {
    const placeholder = Center(child: Icon(Icons.memory, size: 20));
    final url = option.imageUrl;
    return Container(width: 36, height: 36, color: Colors.white,
      child: url == null || url.isEmpty ? placeholder : Image.network(url,
        fit: BoxFit.contain, webHtmlElementStrategy: EngiProductCard.imageStrategy(url),
        errorBuilder: (_, _, _) => placeholder));
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, area) {
    final theme = Theme.of(context);
    final wide = widget.showWelcome && area.maxWidth >= 660;
    final inset = EngiContent.insetFor(area.maxWidth);
    final name = widget.displayName?.trim() ?? '';
    final firstName = name.isEmpty ? '' : name.split(RegExp(r'\s+')).first;
    Widget field(VoidCallback submit) => TextField(
      key: widget.shellField ? const ValueKey('global-search') : null,
      controller: widget.controller,
      focusNode: _focus,
      textInputAction: TextInputAction.search,
      textAlignVertical: widget.shellField ? TextAlignVertical.center : null,
      maxLength: widget.maxLength,
      onChanged: widget.onChanged,
      onSubmitted: (_) => submit(),
      onTapOutside: (_) => _focus.unfocus(),
      decoration: InputDecoration(
        isDense: true, hintText: context.tr(widget.hint),
        constraints: widget.shellField ? const BoxConstraints.tightFor(height: 48) : null,
        contentPadding: widget.shellField ? const EdgeInsets.symmetric(horizontal: 12, vertical: 12)
          : widget.inline ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10) : null,
        counterText: widget.maxLength == null ? null : '',
        prefixIcon: widget.inline && !widget.shellField ? null : const Icon(Icons.search, size: 20),
        filled: widget.shellField ? true : null,
        fillColor: widget.shellField ? theme.colorScheme.surfaceContainerLow : null,
        suffixIcon: ListenableBuilder(listenable: widget.controller, builder: (context, _) {
          final canClear = widget.onClear != null && widget.controller.text.isNotEmpty;
          return Row(mainAxisSize: MainAxisSize.min, children: [
            if (widget.recentSearches.isNotEmpty && widget.controller.text.isEmpty)
              PopupMenuButton<String>(
                tooltip: context.tr('Recent searches'),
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
            if (widget.shellField && !canClear && area.maxWidth >= 280)
              Padding(padding: const EdgeInsets.only(right: 10), child: Center(widthFactor: 1,
                child: DecoratedBox(decoration: BoxDecoration(border: Border.all(color: theme.colorScheme.outlineVariant),
                  borderRadius: BorderRadius.circular(5)), child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(theme.platform == TargetPlatform.macOS ? '⌘ K' : 'Ctrl K', style: theme.textTheme.labelSmall))))),
            if (!widget.shellField || canClear) IconButton(
              tooltip: context.tr(canClear ? 'Clear search' : widget.searchTooltip),
              onPressed: canClear ? widget.onClear : () => widget.onSubmitted(widget.controller.text),
              icon: Icon(canClear ? Icons.close : widget.inline ? Icons.search : Icons.arrow_forward, size: 18),
            ),
          ]);
        }),
      ),
    );
    final search = widget.suggestions == null
      ? field(() => widget.onSubmitted(widget.controller.text))
      : LayoutBuilder(builder: (context, fieldArea) => RawAutocomplete<EngiSearchSuggestion>(
        textEditingController: widget.controller,
        focusNode: _focus,
        displayStringForOption: (option) => option.name,
        optionsBuilder: (value) => widget.suggestions!(value.text),
        onSelected: (option) {
          _focus.unfocus();
          if (widget.onSuggestionSelected != null) {
            widget.onSuggestionSelected!(option);
          } else {
            widget.onSubmitted(option.name);
          }
        },
        // Enter submits the typed query, never the highlighted suggestion.
        fieldViewBuilder: (context, controller, focus, submit) =>
          field(() {
            widget.onSubmitted(controller.text);
            _focus.unfocus();
          }),
        optionsViewBuilder: (context, select, options) => Align(
          alignment: AlignmentDirectional.topStart,
          child: TextFieldTapRegion(child: Material(
            elevation: 4, color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(10), clipBehavior: Clip.antiAlias,
            child: SizedBox(width: fieldArea.maxWidth.clamp(0.0, 460.0).toDouble(),
              child: ConstrainedBox(constraints: const BoxConstraints(maxHeight: 256),
                child: ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 4), children: [
                  for (final (index, option) in options.indexed)
                    Builder(builder: (context) => ListTile(
                      key: ValueKey('search-suggestion-${option.id}'),
                      dense: true, visualDensity: VisualDensity.compact,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                      selected: AutocompleteHighlightedOption.of(context) == index,
                      leading: _thumbnail(option),
                      title: _highlight(option.name, widget.controller.text),
                      subtitle: option.supplier.isEmpty ? null :
                        Text(option.supplier, maxLines: 1, overflow: TextOverflow.ellipsis),
                      trailing: Text(option.price, style: theme.textTheme.labelMedium?.copyWith(
                        color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
                      onTap: () => select(option),
                    )),
                ]))),
          )),
        ),
      ));
    if (widget.inline) return search;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: inset, vertical: 12),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: theme.colorScheme.outlineVariant))),
      child: Center(heightFactor: 1, child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: EngiContent.maxWidth),
        child: widget.scopeLabel != null
          ? LayoutBuilder(builder: (context, local) {
            final label = Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.tune, size: 20, color: theme.colorScheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Flexible(child: Text(widget.scopeLabel!, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600))),
            ]);
            if (local.maxWidth < 600) {
              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [label,
                const SizedBox(height: 8), search]);
            }
            return Row(children: [
              Expanded(child: label),
              const SizedBox(width: 16),
              Flexible(flex: 2, child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520), child: search)),
            ]);
          })
          : wide ? Row(children: [
          Flexible(flex: 3, child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620), child: search)),
          const Spacer(),
          Expanded(flex: 2, child: Column(
            crossAxisAlignment: CrossAxisAlignment.end, mainAxisSize: MainAxisSize.min,
            children: [
              Text(firstName.isEmpty ? 'Welcome' : 'Welcome, $firstName',
                maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
              EngiText('Engineering workspace', maxLines: 1, overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall),
            ],
          )),
        ]) : search,
      )),
    );
  });
}
