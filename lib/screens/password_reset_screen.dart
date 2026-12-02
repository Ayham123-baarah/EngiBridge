import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_auth_backdrop.dart';
import '../design_system/widgets/engi_brand.dart';
import '../services/auth_session.dart';

class PasswordResetScreen extends StatefulWidget {
  const PasswordResetScreen({super.key, required this.session, this.initialEmail = ''});
  final AuthSession session;
  final String initialEmail;

  @override
  State<PasswordResetScreen> createState() => _PasswordResetScreenState();
}

class _PasswordResetScreenState extends State<PasswordResetScreen> {
  late final _email = TextEditingController(text: widget.initialEmail);
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  GlobalKey<FormState> _form = GlobalKey<FormState>();
  String? _id;
  String? _target;
  String? _message;
  bool _error = false;
  bool _busy = false;
  bool _done = false;
  bool _showPassword = false;
  bool _showConfirm = false;
  int _resendSeconds = 0;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _email.dispose();
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _resendSeconds = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) { timer.cancel(); return; }
      setState(() => _resendSeconds--);
      if (_resendSeconds <= 0) timer.cancel();
    });
  }

  String? _emailError(String? value) {
    final email = value?.trim() ?? '';
    return email.length <= 254 && RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
        ? null : 'Enter a valid email address';
  }

  String? _passwordError(String? value) {
    final password = value ?? '';
    return password.length >= 8 && password.length <= 128 &&
        RegExp(r'[A-Za-z]').hasMatch(password) && RegExp(r'[0-9]').hasMatch(password)
        ? null : 'Use 8–128 characters, a letter and a number';
  }

  Future<void> _send({bool resend = false}) async {
    if (_busy || _done || _resendSeconds > 0) return;
    if (!resend && !(_form.currentState?.validate() ?? false)) return;
    final email = resend ? _target! : _email.text.trim();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _busy = true; _message = null; });
    try {
      final id = await widget.session.requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        if (_id == null) _form = GlobalKey<FormState>();
        _id = id;
        _target = email;
        _code.clear();
        _message = 'If your account is eligible, a reset code will arrive. Check your inbox and spam folder.';
        _error = false;
        _startCooldown();
      });
    } on AuthApiException catch (error) {
      if (mounted) setState(() { _message = error.message; _error = true; });
    } catch (_) {
      if (mounted) setState(() { _message = 'Unable to request a code. Try again.'; _error = true; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reset() async {
    final id = _id;
    if (_busy || _done || id == null || !(_form.currentState?.validate() ?? false)) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _busy = true; _message = null; });
    try {
      await widget.session.completePasswordReset(id, _code.text, _password.text);
      if (!mounted) return;
      _timer?.cancel();
      setState(() {
        _done = true;
        _code.clear();
        _password.clear();
        _confirm.clear();
      });
    } on AuthApiException catch (error) {
      if (mounted) setState(() { _message = error.message; _error = true; });
    } catch (_) {
      if (mounted) setState(() { _message = 'Unable to reset your password. Try again.'; _error = true; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _back() {
    if (_busy) return;
    Navigator.of(context).pop(_done ? _target : null);
  }

  InputDecoration _decoration(String label, IconData icon, {Widget? suffix}) =>
      InputDecoration(labelText: label, prefixIcon: Icon(icon), suffixIcon: suffix,
        isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)));

  Widget _passwordField({required bool confirmation}) {
    final visible = confirmation ? _showConfirm : _showPassword;
    return TextFormField(
      key: ValueKey(confirmation ? 'reset-confirm' : 'reset-password'),
      controller: confirmation ? _confirm : _password,
      obscureText: !visible,
      enabled: !_busy,
      textInputAction: confirmation ? TextInputAction.done : TextInputAction.next,
      autofillHints: const [AutofillHints.newPassword],
      validator: confirmation
          ? (value) => value == _password.text && (value?.isNotEmpty ?? false)
              ? null : 'Passwords do not match'
          : _passwordError,
      decoration: _decoration(confirmation ? 'Confirm password' : 'New password',
        Icons.lock_outline, suffix: IconButton(
          tooltip: visible ? 'Hide password' : 'Show password',
          onPressed: _busy ? null : () => setState(() {
            if (confirmation) { _showConfirm = !_showConfirm; }
            else { _showPassword = !_showPassword; }
          }),
          icon: Icon(visible ? Icons.visibility_off_outlined : Icons.visibility_outlined),
        )),
    );
  }

  Widget _button(String label, VoidCallback action) => FilledButton(
    onPressed: _busy ? null : action,
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 50),
      backgroundColor: EngiColors.accent,
      foregroundColor: EngiColors.accentInk,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: _busy
        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
        : Text(label),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 240);
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        body: Stack(fit: StackFit.expand, children: [
          const EngiAuthBackdrop(),
          SafeArea(child: Center(child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 470),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: scheme.brightness == Brightness.light
                      ? Color.lerp(scheme.surface, Colors.white, .67) : scheme.surface,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: scheme.outlineVariant),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: .32),
                      blurRadius: 42, offset: const Offset(0, 18)),
                  ],
                ),
                child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(child: EngiBrand(onBrown: scheme.brightness == Brightness.dark)),
                    const SizedBox(height: 8),
                    Text('BUILD · CONNECT · INNOVATE', textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.1)),
                    const SizedBox(height: 12),
                    const Divider(),
                    AnimatedSwitcher(
                      duration: motion,
                      child: Column(
                        key: ValueKey(_done ? 'success' : _id == null ? 'email' : 'reset'),
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle, color: scheme.secondary.withValues(alpha: .12)),
                            child: Icon(_done ? Icons.check_circle_outline :
                              _id == null ? Icons.key_outlined : Icons.lock_reset,
                              size: 34, color: scheme.secondary),
                          )),
                          const SizedBox(height: 12),
                          Text(_done ? 'Password reset successfully' :
                            _id == null ? 'Forgot your password?' : 'Create a new password',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Text(_done ? 'Your old sessions have been signed out. Sign in with your new password.' :
                            _id == null ? 'Enter your email to request a password reset code.' :
                            'Enter the six-digit code sent to your email and choose a new password.',
                            textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                          const SizedBox(height: 20),
                          if (_done)
                            _button('Back to sign in', _back)
                          else
                            Form(
                              key: _form,
                              child: _id == null ? TextFormField(
                                key: const ValueKey('reset-email'),
                                controller: _email,
                                enabled: !_busy,
                                validator: _emailError,
                                keyboardType: TextInputType.emailAddress,
                                autofillHints: const [AutofillHints.email],
                                decoration: _decoration('Email address', Icons.mail_outline),
                              ) : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                                Text(_target!, textAlign: TextAlign.center,
                                  style: TextStyle(color: scheme.secondary, fontWeight: FontWeight.w600)),
                                const SizedBox(height: 12),
                                TextFormField(
                                  key: const ValueKey('reset-code'),
                                  controller: _code, enabled: !_busy,
                                  textAlign: TextAlign.center,
                                  keyboardType: TextInputType.number,
                                  autofillHints: const [AutofillHints.oneTimeCode],
                                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                                  validator: (value) => RegExp(r'^\d{6}$').hasMatch(value ?? '') ? null : 'Enter the six-digit code',
                                  decoration: _decoration('Reset code', Icons.pin_outlined),
                                ),
                                const SizedBox(height: 8),
                                TextButton(
                                  onPressed: _busy || _resendSeconds > 0 ? null : () => _send(resend: true),
                                  child: Text(_resendSeconds > 0 ? 'Resend in $_resendSeconds s' : 'Resend code'),
                                ),
                                const SizedBox(height: 8),
                                _passwordField(confirmation: false),
                                const SizedBox(height: 12),
                                _passwordField(confirmation: true),
                                const SizedBox(height: 8),
                                const Text('8–128 characters · One letter · One number',
                                  textAlign: TextAlign.center),
                              ]),
                            ),
                        ],
                      ),
                    ),
                    if (!_done) ...[
                      if (_message != null) ...[
                        const SizedBox(height: 12),
                        Semantics(liveRegion: true, child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: (_error ? scheme.error : scheme.secondary).withValues(alpha: .09),
                            borderRadius: BorderRadius.circular(10)),
                          child: Text(_message!, style: TextStyle(
                            color: _error ? scheme.error : scheme.secondary)),
                        )),
                      ],
                      const SizedBox(height: 16),
                      _button(_id == null ? 'Send reset code' : 'Reset password',
                        _id == null ? () => _send() : _reset),
                      const SizedBox(height: 8),
                      TextButton.icon(onPressed: _busy ? null : _back,
                        icon: const Icon(Icons.arrow_back), label: const Text('Back to sign in')),
                    ],
                  ],
                ),
              ),
            ),
          ))),
        ]),
      ),
    );
  }
}
