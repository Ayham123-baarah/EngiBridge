import 'package:flutter/material.dart';

Future<String?> confirmAccountDeletion(BuildContext context, {
  required String email,
  required bool administrative,
}) => showDialog<String>(
  context: context,
  builder: (_) => DeleteAccountDialog(email: email, administrative: administrative),
);

class DeleteAccountDialog extends StatefulWidget {
  const DeleteAccountDialog({super.key, required this.email, required this.administrative});
  final String email;
  final bool administrative;

  @override
  State<DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<DeleteAccountDialog> {
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _visible = false;

  @override
  void dispose() {
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ready = _password.text.isNotEmpty && _confirmation.text == 'DELETE';
    return AlertDialog(
      icon: Icon(Icons.warning_amber_rounded, color: scheme.error, size: 36),
      title: const Text('Delete account permanently?'),
      content: SizedBox(width: 400, child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(widget.email, style: const TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            const Text('The account, its listings, photos, favorites, verification records and conversations (including messages for both participants) will be permanently deleted. Administrative audit records and order history are retained. Pending orders are cancelled; accepted orders must be resolved before deletion. This cannot be undone.'),
            const SizedBox(height: 20),
            TextField(
              key: const ValueKey('delete-current-password'),
              controller: _password,
              obscureText: !_visible,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: widget.administrative ? 'Your owner password' : 'Your current password',
                prefixIcon: const Icon(Icons.lock_outline),
                suffixIcon: IconButton(
                  tooltip: _visible ? 'Hide password' : 'Show password',
                  icon: Icon(_visible ? Icons.visibility_off : Icons.visibility_outlined),
                  onPressed: () => setState(() => _visible = !_visible),
                ),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('delete-confirmation'),
              controller: _confirmation,
              autocorrect: false,
              enableSuggestions: false,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Type DELETE to confirm'),
            ),
          ],
        ),
      )),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const ValueKey('delete-confirm-button'),
          style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
          onPressed: ready ? () => Navigator.pop(context, _password.text) : null,
          child: const Text('Delete permanently'),
        ),
      ],
    );
  }
}
