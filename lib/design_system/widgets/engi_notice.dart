import 'package:flutter/material.dart';
import '../design_tokens.dart';

enum EngiNoticeKind { success, error, info }

/// Shared feedback style; uses Flutter's accessible, queued ScaffoldMessenger.
abstract final class EngiNotice {
  static void show(BuildContext context, String message,
      {EngiNoticeKind kind = EngiNoticeKind.info}) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color) = switch (kind) {
      EngiNoticeKind.success => (Icons.check_circle_outline, EngiColors.accentDark),
      EngiNoticeKind.error => (Icons.error_outline, scheme.error),
      EngiNoticeKind.info => (Icons.info_outline, scheme.primary),
    };
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      backgroundColor: scheme.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: color)),
      content: Row(children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 12),
        Expanded(child: Text(message, style: TextStyle(color: scheme.onSurface))),
      ]),
      showCloseIcon: true, closeIconColor: scheme.onSurface,
      duration: Duration(seconds: kind == EngiNoticeKind.error ? 6 : 3),
    ));
  }
}
