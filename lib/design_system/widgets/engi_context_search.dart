import 'package:flutter/material.dart';

/// The shell owns the input; retained workspaces own their search behaviour.
class EngiContextSearch extends ValueNotifier<String> {
  EngiContextSearch(super.value);
  final controller = TextEditingController();
  final focusNode = FocusNode();

  void updateHint(String hint) {
    if (value == hint) return;
    value = hint;
  }

  @override
  void dispose() {
    controller.dispose();
    focusNode.dispose();
    super.dispose();
  }
}
