import '../l10n/engi_localization.dart';
import 'package:flutter/material.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../services/auth_session.dart';
import '../design_system/design_tokens.dart';

class SellerContactPage extends StatefulWidget {
  const SellerContactPage({super.key, required this.displayName, this.loadContact, this.saveContact, this.embedded = false, this.onManageCommunityBlocks});
  final VoidCallback? onManageCommunityBlocks;
  final String displayName;
  final bool embedded;
  final Future<Map<String, dynamic>> Function()? loadContact;
  final Future<void> Function(Map<String, dynamic>)? saveContact;

  @override
  State<SellerContactPage> createState() => _SellerContactPageState();
}

class _SellerContactPageState extends State<SellerContactPage> {
  final _number = TextEditingController();
  bool _share = false;
  bool _savedShare = false;
  String _savedNumber = '';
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
      final data = await (widget.loadContact?.call() ?? authSession.authorizedRequest('GET', '/auth/me/contact'));
      if (!mounted) return;
      setState(() {
        _number.text = data['whatsappNumber'] as String? ?? '';
        _share = data['shareWhatsapp'] == true;
        _savedShare = _share;
        _savedNumber = _number.text;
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
      final body = <String, dynamic>{
        'whatsappNumber': number.isEmpty ? null : number, 'shareWhatsapp': _share,
      };
      if (widget.saveContact != null) {
        await widget.saveContact!(body);
      } else {
        await authSession.authorizedRequest('PATCH', '/auth/me/contact', body: body);
      }
      if (!mounted) return;
      if (widget.embedded) {
        setState(() { _saving = false; _savedShare = _share; _savedNumber = number; });
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: EngiText('Contact settings saved.')));
      } else {
        Navigator.pop(context, true);
      }
    } on AuthApiException catch (e) {
      if (mounted) setState(() { _saving = false; _error = e.message; });
    } catch (_) {
      if (mounted) setState(() { _saving = false; _error = 'Could not save settings.'; });
    }
  }

  Widget _panel(Widget child) => Card(
    margin: EdgeInsets.zero,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(EngiRadius.lg),
      side: BorderSide(color: Theme.of(context).dividerColor)),
    elevation: 0,
    child: Padding(padding: const EdgeInsets.all(24), child: child),
  );

  Widget _settings(BuildContext context) {
    final theme = Theme.of(context);
    return _panel(Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          CircleAvatar(backgroundColor: EngiColors.accent.withValues(alpha: .15),
            foregroundColor: theme.colorScheme.secondary, child: const Icon(Icons.chat_outlined)),
          const SizedBox(width: 12),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            EngiText('WhatsApp', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
            EngiText('Optional contact method', style: theme.textTheme.bodySmall),
          ])),
        ]),
        const SizedBox(height: 24),
        const EngiText('Phone number', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        TextField(controller: _number, enabled: !_saving, keyboardType: TextInputType.phone,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(hintText: '+970599000000',
            prefixIcon: const Icon(Icons.phone_outlined), helperText: context.tr('Use + and country code, without spaces.'),
            helperMaxLines: 2, border: const OutlineInputBorder())),
        const SizedBox(height: 24),
        const Divider(),
        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero, value: _share,
          onChanged: _saving ? null : (value) => setState(() => _share = value),
          title: const EngiText('Allow buyers to contact me', style: TextStyle(fontWeight: FontWeight.w600)),
          subtitle: const EngiText('Share your number with signed-in buyers on your published listings.'),
        ),
        const SizedBox(height: 12),
        if (_error != null) ...[
          EngiText(_error!, style: TextStyle(color: theme.colorScheme.error)),
          const SizedBox(height: 12),
        ],
        Wrap(alignment: WrapAlignment.end, spacing: 12, runSpacing: 8, children: [
          OutlinedButton(onPressed: _saving ? null : () {
            if (widget.embedded) {
              setState(() { _number.text = _savedNumber; _share = _savedShare; _error = null; });
            } else {
              Navigator.pop(context);
            }
          }, child: EngiText(widget.embedded ? 'Discard changes' : 'Cancel')),
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: EngiColors.accent, foregroundColor: EngiColors.accentInk,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14)),
            onPressed: _saving ? null : _save,
            icon: _saving ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.check, size: 20),
            label: EngiText(_saving ? 'Saving...' : 'Save changes')),
        ]),
      ],
    ));
  }

  Widget _privacy(BuildContext context) => _panel(Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(_share ? Icons.visibility_outlined : Icons.lock_outline, size: 28, color: Theme.of(context).colorScheme.secondary),
      const SizedBox(height: 12),
      EngiText('Contact visibility', style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      EngiText(_share ? (_savedShare ? 'Shared' : 'Shared when saved') : (_savedShare ? 'Private when saved' : 'Private'), style: TextStyle(
        fontWeight: FontWeight.w700, color: _share ? Theme.of(context).colorScheme.secondary : Theme.of(context).colorScheme.onSurface)),
      const SizedBox(height: 10),
      EngiText(_share
        ? 'Signed-in buyers will be able to open WhatsApp from your published listings after you save.'
        : 'Buyers cannot retrieve your WhatsApp number while sharing is off.'),
      const SizedBox(height: 16),
      const Divider(),
      const SizedBox(height: 8),
      const EngiText('Your email is never shown in seller contact details. Buyers may save a shared phone number outside EngiBridge.'),
    ],
  ));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final body = SafeArea(child: LayoutBuilder(builder: (context, viewport) {
        final wide = viewport.maxWidth >= 850;
        return EngiPageScroll(maxWidth: 1000,
          padding: EdgeInsets.all(wide ? 32 : 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              EngiText('Seller contact', style: theme.textTheme.headlineMedium?.copyWith(
                fontFamily: 'EngiSerif', fontWeight: FontWeight.w700, color: theme.colorScheme.primary)),
              const SizedBox(height: 8),
              const EngiText('Choose how buyers can reach you on EngiBridge.'),
              const SizedBox(height: 24),
              if (!widget.embedded) _panel(Row(children: [
                const CircleAvatar(radius: 23, backgroundColor: EngiColors.accent,
                  foregroundColor: EngiColors.accentInk, child: Icon(Icons.person_outline)),
                const SizedBox(width: 14),
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(widget.displayName.isEmpty ? context.tr('My account') : widget.displayName,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  const EngiText('Seller account'),
                ])),
              ])),
              if (!widget.embedded) const SizedBox(height: 20),
              if (_loading) const Center(child: CircularProgressIndicator())
              else if (_loadFailed) _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                EngiText(_error ?? 'Could not load contact settings.'),
                TextButton(onPressed: _load, child: const EngiText('Retry')),
              ]))
              else if (wide) Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(flex: 2, child: _settings(context)),
                const SizedBox(width: 20),
                Expanded(child: _privacy(context)),
              ])
              else ...[
                _settings(context),
                const SizedBox(height: 16),
                _privacy(context),
              ],
              if (widget.onManageCommunityBlocks != null) ...[
                const SizedBox(height:20),
                _panel(ListTile(leading:const Icon(Icons.block),title:Text(context.isArabic?'الأعضاء المحظورون':'Blocked community members'),
                  subtitle:Text(context.isArabic?'إدارة الحظر داخل المجتمع':'Manage your community blocks'),
                  trailing:const Icon(Icons.chevron_right),onTap:widget.onManageCommunityBlocks)),
              ],
            ]),
        );
      }));
    return widget.embedded ? body : Scaffold(appBar: AppBar(title: const EngiText('Account settings')), body: body);
  }
}
