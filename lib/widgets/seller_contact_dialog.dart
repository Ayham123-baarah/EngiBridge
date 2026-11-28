import 'package:flutter/material.dart';
import '../services/auth_session.dart';

class SellerContactDialog extends StatefulWidget {
  const SellerContactDialog({super.key});
  @override
  State<SellerContactDialog> createState() => _SellerContactDialogState();
}

class _SellerContactDialogState extends State<SellerContactDialog> {
  final _number = TextEditingController();
  bool _share = false;
  bool _loading = true;
  bool _saving = false;
  bool _loadFailed = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _loadFailed = false; _error = null; });
    try {
      final data = await authSession.authorizedRequest('GET', '/auth/me/contact');
      if (!mounted) return;
      setState(() {
        _number.text = data['whatsappNumber'] as String? ?? '';
        _share = data['shareWhatsapp'] == true;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() { _loading = false; _loadFailed = true; _error = 'Could not load contact settings.'; });
    }
  }

  @override
  void dispose() {
    _number.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final number = _number.text.trim();
    if ((number.isNotEmpty && !RegExp(r'^\+[1-9]\d{7,14}$').hasMatch(number)) ||
        (_share && number.isEmpty)) {
      setState(() => _error = 'Enter a valid international number, including + and country code.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      await authSession.authorizedRequest('PATCH', '/auth/me/contact', body: {
        'whatsappNumber': number.isEmpty ? null : number, 'shareWhatsapp': _share,
      });
      if (mounted) Navigator.pop(context, true);
    } on AuthApiException catch (e) {
      if (mounted) setState(() { _saving = false; _error = e.message; });
    } catch (_) {
      if (mounted) setState(() { _saving = false; _error = 'Could not save settings.'; });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Seller contact settings'),
    content: SizedBox(width: 400, child: SingleChildScrollView(child: Column(
      mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_loading) const LinearProgressIndicator()
        else if (_loadFailed)
          TextButton(onPressed: _load, child: const Text('Retry'))
        else ...[
          TextField(controller: _number, enabled: !_saving, keyboardType: TextInputType.phone,
            decoration: const InputDecoration(labelText: 'WhatsApp number (optional)', hintText: '+970...')),
          SwitchListTile(contentPadding: EdgeInsets.zero, value: _share,
            onChanged: _saving ? null : (value) => setState(() => _share = value),
            title: const Text('Share with signed-in buyers')),
          const Text('Your number is private unless you enable sharing. Buyers may save the number outside EngiBridge.'),
        ],
        if (_error != null) Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ],
    ))),
    actions: [
      TextButton(onPressed: _saving ? null : () => Navigator.pop(context), child: const Text('Cancel')),
      FilledButton(onPressed: _loading || _saving || _loadFailed ? null : _save,
        child: const Text('Save')),
    ],
  );
}
