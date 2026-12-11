import 'package:flutter/material.dart';

/// The shell owns the input; retained workspaces own their search behaviour.
class EngiContextSearch extends ValueNotifier<String> {
  EngiContextSearch(super.value);
  final controller = TextEditingController();
  final focusNode = FocusNode();

  List<String> recentSearches = const [];

  void sync(String hint, String query, List<String> recent) {
    if (controller.text != query) {
      controller.value = TextEditingValue(text: query,
        selection: TextSelection.collapsed(offset: query.length));
    }
    final changed = recentSearches.length != recent.length ||
        !Iterable<int>.generate(recent.length).every((i) => recentSearches[i] == recent[i]);
    if (changed) recentSearches = List.unmodifiable(recent);
    if (value != hint) {
      value = hint;
    } else if (changed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }
}
