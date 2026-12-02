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
  final _codeFocus = FocusNode();
  bool _codeInvalid = false;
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
    _codeFocus.dispose();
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
        _codeInvalid = false;
        _message = null;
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
    if (_busy || _done || id == null) return;
    final validCode = RegExp(r'^\d{6}$').hasMatch(_code.text);
    final validForm = _form.currentState?.validate() ?? false;
    setState(() => _codeInvalid = !validCode);
    if (!validCode || !validForm) return;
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
        isDense: true,
        filled: true,
        fillColor: Theme.of(context).brightness == Brightness.light
            ? Color.lerp(Theme.of(context).colorScheme.surface, Colors.white, .8)
            : Theme.of(context).colorScheme.surface,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(9)));

  Widget _passwordField({required bool confirmation}) {
    final visible = confirmation ? _showConfirm : _showPassword;
    return TextFormField(
      key: ValueKey(confirmation ? 'reset-confirm' : 'reset-password'),
      controller: confirmation ? _confirm : _password,
      obscureText: !visible,
      enabled: !_busy,
      textInputAction: confirmation ? TextInputAction.done : TextInputAction.next,
      autofillHints: const [AutofillHints.newPassword],
      autovalidateMode: AutovalidateMode.onUserInteraction,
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

  Widget _otpField(ColorScheme scheme, Duration motion) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Reset code', textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Directionality(
          textDirection: TextDirection.ltr,
          child: ListenableBuilder(
            listenable: Listenable.merge([_code, _codeFocus]),
            builder: (context, _) => SizedBox(
              height: 46,
              child: Stack(fit: StackFit.expand, children: [
                ExcludeSemantics(child: Row(children: [
                  for (var i = 0; i < 6; i++) ...[
                    if (i > 0) const SizedBox(width: 6),
                    Expanded(child: AnimatedContainer(
                      duration: motion,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i < _code.text.length
                            ? scheme.secondary.withValues(alpha: .09) : scheme.surface,
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: _codeInvalid ? scheme.error :
                            _codeFocus.hasFocus && i == _code.text.length
                              ? scheme.secondary : scheme.outlineVariant,
                        ),
                      ),
                      child: Text(i < _code.text.length ? _code.text[i] : '',
                        style: TextStyle(color: scheme.secondary, fontSize: 24, fontWeight: FontWeight.w600)),
                    )),
                  ],
                ])),
                Semantics(label: 'Six-digit reset code', child: TextField(
                  key: const ValueKey('reset-code'),
                  controller: _code, focusNode: _codeFocus, enabled: !_busy,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.transparent),
                  showCursor: false,
                  decoration: const InputDecoration(filled: false, border: InputBorder.none,
                    enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
                    disabledBorder: InputBorder.none, contentPadding: EdgeInsets.zero),
                  onChanged: (_) { if (_codeInvalid) setState(() => _codeInvalid = false); },
                )),
              ]),
            ),
          ),
        ),
        if (_codeInvalid)
          Text('Enter the six-digit code', textAlign: TextAlign.center,
            style: TextStyle(color: scheme.error, fontSize: 12)),
      ],
    );
  }

  Widget _requirements(ColorScheme scheme) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: _password,
    builder: (context, value, _) {
      final password = value.text;
      final requirements = [
        (password.length >= 8 && password.length <= 128, '8–128 characters'),
        (RegExp(r'[A-Za-z]').hasMatch(password), 'One letter'),
        (RegExp(r'[0-9]').hasMatch(password), 'One number'),
      ];
      return Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 3,
        children: [
          for (final requirement in requirements)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(requirement.$1 ? Icons.check_circle_outline : Icons.circle_outlined,
                size: 13, color: requirement.$1 ? scheme.secondary : scheme.onSurfaceVariant),
              const SizedBox(width: 3),
              Text(requirement.$2, style: TextStyle(fontSize: 11,
                color: requirement.$1 ? scheme.secondary : scheme.onSurfaceVariant)),
            ]),
        ]);
    },
  );

  Widget _button(String label, VoidCallback action) => FilledButton(
    onPressed: _busy ? null : action,
    style: FilledButton.styleFrom(
      minimumSize: const Size(0, 46),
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
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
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
                child: AnimatedSize(
                  duration: motion,
                  curve: Curves.easeInOutCubic,
                  alignment: Alignment.topCenter,
                  child: Column(mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Center(child: EngiBrand(onBrown: scheme.brightness == Brightness.dark)),
                    const SizedBox(height: 8),
                    Text('BUILD · CONNECT · INNOVATE', textAlign: TextAlign.center,
                      style: theme.textTheme.labelSmall?.copyWith(letterSpacing: 1.1)),
                    const SizedBox(height: 6),
                    const Divider(height: 12),
                    AnimatedSwitcher(
                      duration: motion,
                      switchInCurve: Curves.easeOutCubic,
                      child: Column(
                        key: ValueKey(_done ? 'success' : _id == null ? 'email' : 'reset'),
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Center(child: TweenAnimationBuilder<double>(
                            tween: Tween(begin: _done && motion != Duration.zero ? .65 : 1, end: 1),
                            duration: motion,
                            curve: Curves.easeOutBack,
                            builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle, color: scheme.secondary.withValues(alpha: .12)),
                              child: Icon(_done ? Icons.check_circle_outline :
                                _id == null ? Icons.key_outlined : Icons.lock_reset,
                                size: 26, color: scheme.secondary),
                            ),
                          )),
                          const SizedBox(height: 7),
                          Text(_done ? 'Password reset successfully' :
                            _id == null ? 'Forgot your password?' : 'Create a new password',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: scheme.primary)),
                          const SizedBox(height: 8),
                          Text(_done ? 'Your old sessions have been signed out. Sign in with your new password.' :
                            _id == null ? 'Enter your email to request a password reset code.' :
                            'If eligible, a code will arrive by email. Check your inbox and spam folder.',
                            textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
                          const SizedBox(height: 12),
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
                                const SizedBox(height: 8),
                                _otpField(scheme, motion),
                                TextButton(
                                  onPressed: _busy || _resendSeconds > 0 ? null : () => _send(resend: true),
                                  style: TextButton.styleFrom(
                                    foregroundColor: scheme.secondary,
                                    visualDensity: VisualDensity.compact,
                                  ),
                                  child: Text(_resendSeconds > 0
                                      ? 'Resend in ${(_resendSeconds ~/ 60).toString().padLeft(2, '0')}:${(_resendSeconds % 60).toString().padLeft(2, '0')}'
                                      : 'Resend code'),
                                ),
                                const SizedBox(height: 8),
                                _passwordField(confirmation: false),
                                const SizedBox(height: 12),
                                _passwordField(confirmation: true),
                                const SizedBox(height: 8),
                                _requirements(scheme),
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
                      const SizedBox(height: 10),
                      _button(_id == null ? 'Send reset code' : 'Reset password',
                        _id == null ? () => _send() : _reset),
                      const SizedBox(height: 8),
                      TextButton.icon(onPressed: _busy ? null : _back,
                        icon: const Icon(Icons.arrow_back), label: const Text('Back to sign in')),
                    ],
                  ],
                )),
              ),
            ),
          ))),
        ]),
      ),
    );
  }
}
