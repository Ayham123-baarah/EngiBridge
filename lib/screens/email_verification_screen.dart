import '../l10n/engi_localization.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_auth_backdrop.dart';
import '../design_system/widgets/engi_brand.dart';
import '../services/auth_session.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key, required this.session});

  final AuthSession session;

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final _code = TextEditingController();
  final _focus = FocusNode();
  bool _verified = false;
  bool _hovered = false;
  EmailVerificationChallenge? _challenge;
  DateTime? _resendAt;
  Timer? _timer;
  bool _busy = false;
  bool _locked = false;
  String? _message;
  bool _error = false;

  int get _wait {
    final remaining = _resendAt?.difference(DateTime.now()).inMilliseconds ?? 0;
    return remaining > 0 ? (remaining / 1000).ceil() : 0;
  }

  String _clock(int seconds) =>
      '${(seconds ~/ 60).toString().padLeft(2, '0')}:${(seconds % 60).toString().padLeft(2, '0')}';

  int get _remaining {
    final ms = _challenge?.expiresAt.difference(DateTime.now()).inMilliseconds ?? 0;
    return ms > 0 ? (ms / 1000).ceil() : 0;
  }

  bool get _expired => _challenge != null &&
      !_challenge!.expiresAt.isAfter(DateTime.now());

  @override
  void dispose() {
    _timer?.cancel();
    _focus.dispose();
    _code.dispose();
    super.dispose();
  }

  void _tick() {
    _timer ??= Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (_wait == 0 && (_challenge == null || _expired || _locked)) {
        _timer?.cancel();
        _timer = null;
      }
    });
  }

  Future<void> _send() async {
    if (_busy || _wait > 0) return;
    setState(() { _busy = true; _message = null; });
    try {
      final result = await widget.session.sendVerificationCode();
      if (!mounted) return;
      setState(() {
        _challenge = result;
        _resendAt = DateTime.now().add(const Duration(seconds: 60));
        _locked = false;
        _code.clear();
        _message = 'Check your inbox and spam folder for the code.';
        _error = false;
      });
      _tick();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !_locked && !_expired) _focus.requestFocus();
      });
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.message;
        _error = true;
        if (error.statusCode == 429) {
          _resendAt = DateTime.now().add(const Duration(seconds: 60));
        }
      });
      _tick();
    } catch (_) {
      if (mounted) setState(() { _message = 'Unable to send the code. Try again.'; _error = true; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeEmail() async {
    if (_busy || _verified || widget.session.user?.role != 'USER') return;
    final corrected = await showDialog<({String email, String password})>(
      context: context,
      builder: (_) => const _CorrectEmailDialog(),
    );
    if (!mounted || corrected == null) return;
    setState(() { _busy = true; _message = null; });
    try {
      await widget.session.correctUnverifiedEmail(corrected.email, corrected.password);
    } on AuthApiException catch (error) {
      if (mounted) setState(() { _message = error.message; _error = true; });
    } catch (_) {
      if (mounted) {
        setState(() {
          _message = 'Unable to change your email. Try again.';
          _error = true;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _confirm() async {
    final challenge = _challenge;
    if (_busy || _locked || _expired || challenge == null || _code.text.length != 6) return;
    setState(() { _busy = true; _message = null; });
    try {
      await widget.session.confirmVerificationCode(challenge.id, _code.text,
        onVerified: () async {
          if (!mounted) return;
          _focus.unfocus();
          _timer?.cancel();
          setState(() { _verified = true; _message = null; _code.clear(); });
          if (!MediaQuery.disableAnimationsOf(context)) {
            await Future<void>.delayed(const Duration(milliseconds: 1800));
          }
        },
      );
    } on AuthApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _message = error.message;
        _error = true;
        if (error.code == 'VERIFICATION_LOCKED' || error.code == 'VERIFICATION_EXPIRED') {
          _locked = true;
        }
      });
    } catch (_) {
      if (mounted) setState(() { _message = 'Unable to verify the code. Try again.'; _error = true; });
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _otpField(BuildContext context, Duration motion) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = !_busy && !_locked && !_expired;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ListenableBuilder(
        listenable: Listenable.merge([_code, _focus]),
        builder: (context, _) => SizedBox(
          height: 52,
          child: Stack(fit: StackFit.expand, children: [
            ExcludeSemantics(child: Row(children: [
              for (var index = 0; index < 6; index++) ...[
                if (index > 0) const SizedBox(width: 6),
                Expanded(child: AnimatedContainer(
                  duration: motion,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: index < _code.text.length
                        ? scheme.secondary.withValues(alpha: .09)
                        : scheme.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: enabled && _focus.hasFocus && index == _code.text.length
                          ? scheme.secondary : scheme.outlineVariant,
                      width: enabled && _focus.hasFocus && index == _code.text.length ? 2 : 1,
                    ),
                  ),
                  child: Text(index < _code.text.length ? _code.text[index] : '',
                    style: TextStyle(fontSize: 25, fontWeight: FontWeight.w600, color: scheme.primary)),
                )),
              ],
            ])),
            // One real editable field preserves paste, keyboard and autofill support.
            TextField(
              key: const ValueKey('verification-code'),
              controller: _code, focusNode: _focus, enabled: enabled,
              keyboardType: TextInputType.number, textAlign: TextAlign.center,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              style: const TextStyle(color: Colors.transparent, fontSize: 25),
              cursorColor: Colors.transparent, showCursor: false,
              decoration: const InputDecoration(
                filled: false, border: InputBorder.none, enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none, disabledBorder: InputBorder.none,
                contentPadding: EdgeInsets.zero,
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _confirm(),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero : const Duration(milliseconds: 260);
    final canVerify = !_busy && !_locked && !_expired &&
        _challenge != null && _code.text.length == 6;
    final card = Container(
      padding: const EdgeInsets.fromLTRB(24, 22, 24, 14),
      decoration: BoxDecoration(
        color: scheme.brightness == Brightness.light
            ? Color.lerp(scheme.surface, Colors.white, .67) : scheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: .28), blurRadius: 40,
              spreadRadius: 2, offset: const Offset(0, 16)),
          BoxShadow(color: EngiColors.primary.withValues(alpha: .20),
              blurRadius: 16, offset: const Offset(0, 5)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: EngiBrand(onBrown: scheme.brightness == Brightness.dark)),
          const SizedBox(height: 5),
          EngiText('BUILD · CONNECT · INNOVATE',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(
              letterSpacing: 1.1, color: scheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: .5)),
          const SizedBox(height: 16),
          AnimatedSize(
            duration: motion, curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: AnimatedSwitcher(
              duration: motion,
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(begin: const Offset(0, .04), end: Offset.zero).animate(animation),
                  child: child,
                ),
              ),
              child: Column(
                key: ValueKey(_verified ? 'verified' : _challenge == null ? 'request' : 'code'),
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Center(child: TweenAnimationBuilder<double>(
                    key: ValueKey(_verified),
                    tween: Tween(begin: _verified ? .55 : 1.0, end: 1.0),
                    duration: _verified && motion != Duration.zero
                        ? const Duration(milliseconds: 520) : motion,
                    curve: Curves.easeOutBack,
                    builder: (_, value, child) => Transform.scale(scale: value, child: child),
                    child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(color: scheme.secondary.withValues(alpha: .10), shape: BoxShape.circle),
                      child: Icon(_verified ? Icons.check_circle_outline : Icons.mark_email_read_outlined,
                        size: 28, color: scheme.secondary),
                    ),
                  )),
                  const SizedBox(height: 10),
                  EngiText(_verified ? 'Email verified!' : 'Verify your email',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(fontSize: 25,
                      fontWeight: FontWeight.w700, color: scheme.primary)),
                  const SizedBox(height: 6),
                  EngiText(_verified ? 'Your account is ready. Please sign in again.'
                      : _challenge == null
                          ? 'Request a six-digit code to verify your email address.'
                          : 'Enter the six-digit code sent to your email address.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                  if (_verified) ...[
                    const SizedBox(height: 16),
                    Center(child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: scheme.secondary.withValues(alpha: .10),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.verified_user_outlined, color: scheme.secondary, size: 18),
                        const SizedBox(width: 8),
                        Flexible(child: EngiText('Email address confirmed',
                          style: theme.textTheme.bodySmall?.copyWith(color: scheme.secondary))),
                      ]),
                    )),
                    const SizedBox(height: 16),
                    const Center(child: SizedBox(width: 100, child: LinearProgressIndicator())),
                    const SizedBox(height: 8),
                    EngiText('Returning to sign in…', textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall),
                  ],
                  if (!_verified) ...[
                    const SizedBox(height: 10),
                    Center(child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        color: scheme.secondary.withValues(alpha: .07),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.alternate_email, size: 15, color: scheme.secondary),
                        const SizedBox(width: 7),
                        Flexible(child: Text(widget.session.user?.email ?? '',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600))),
                      ]),
                    )),
                    if (_challenge != null) ...[
                      const SizedBox(height: 16),
                      _otpField(context, motion),
                      const SizedBox(height: 8),
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(Icons.schedule, size: 16, color: scheme.onSurfaceVariant),
                        const SizedBox(width: 5),
                        Flexible(child: EngiText(_locked ? 'Request a new code.'
                            : _expired ? 'Code expired. Request a new one.'
                            : (context.isArabic ? 'تنتهي صلاحية الرمز خلال ${_clock(_remaining)}' : 'Code expires in ${_clock(_remaining)}'),
                          textAlign: TextAlign.center, style: theme.textTheme.bodySmall)),
                      ]),
                    ],
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (_message != null) ...[
            Semantics(liveRegion: true, child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: (_error ? scheme.error : scheme.secondary).withValues(alpha: .08),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(children: [
                Icon(_error ? Icons.error_outline : Icons.info_outline,
                  size: 17, color: _error ? scheme.error : scheme.secondary),
                const SizedBox(width: 8),
                Expanded(child: Text(_message!,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: _error ? scheme.error : scheme.secondary))),
              ]),
            )),
            const SizedBox(height: 10),
          ],
          if (!_verified) AnimatedScale(
            scale: _hovered && !_busy && (_challenge == null ? _wait == 0 : canVerify) ? 1.015 : 1,
            duration: motion,
            child: FilledButton(
            onHover: (value) => setState(() => _hovered = value),
            onPressed: _challenge == null ? (_busy || _wait > 0 ? null : _send) : (canVerify ? _confirm : null),
            style: FilledButton.styleFrom(backgroundColor: EngiColors.accent,
              foregroundColor: EngiColors.accentInk, minimumSize: const Size(0, 48),
              textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              animationDuration: motion),

            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(child: EngiText(_challenge == null ? 'Send verification code' : 'Verify email')),
                    const SizedBox(width: 9), const Icon(Icons.arrow_forward, size: 18),
                  ]),
          )),

          if (!_verified && (_challenge != null || _wait > 0))
            TextButton(onPressed: _busy || _wait > 0 ? null : _send,
              child: Text(_wait > 0 ? (context.isArabic ? 'إعادة الإرسال خلال ${_clock(_wait)}' : 'Resend code in ${_clock(_wait)}') : context.tr('Resend code'))),
          if (!_verified && widget.session.user?.role == 'USER')
            TextButton(
              onPressed: _busy ? null : _changeEmail,
              child: const EngiText('Wrong email? Change it'),
            ),
          if (!_verified) ...[
            const SizedBox(height: 6),
            Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: .5)),
            TextButton(
              onPressed: _busy ? null : () async {
                await widget.session.signOut();
              },
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.arrow_back, size: 16),
                SizedBox(width: 7),
                EngiText('Back to sign in'),
              ]),
            ),
          ],
        ],
      ),
    );
    return Scaffold(body: Stack(fit: StackFit.expand, children: [
      const EngiAuthBackdrop(),
      SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 440),
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 300),
            builder: (_, value, child) => Opacity(opacity: value,
              child: Transform.translate(offset: Offset(0, (1 - value) * 12), child: child)),
            child: card,
          )),
      ))),
    ]));
  }
}

class _CorrectEmailDialog extends StatefulWidget {
  const _CorrectEmailDialog();

  @override
  State<_CorrectEmailDialog> createState() => _CorrectEmailDialogState();
}

class _CorrectEmailDialogState extends State<_CorrectEmailDialog> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _form = GlobalKey<FormState>();

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    Navigator.of(context).pop((email: _email.text.trim(), password: _password.text));
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const EngiText('Correct your email'),
    content: SizedBox(width: 340, child: Form(
      key: _form,
      child: SingleChildScrollView(child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const EngiText('Enter the correct email and your current EngiBridge password. You will sign in again and request a new code.'),
          const SizedBox(height: 16),
          TextFormField(
            controller: _email,
            autofocus: true,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(labelText: 'New email address'),
            validator: (value) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                .hasMatch(value?.trim() ?? '') ? null : 'Enter a valid email address',
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _password,
            obscureText: true,
            enableSuggestions: false,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Current password'),
            validator: (value) => value == null || value.isEmpty ? 'Enter your password' : null,
            onFieldSubmitted: (_) => _submit(),
          ),
        ],
      )),
    )),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: const EngiText('Cancel')),
      FilledButton(onPressed: _submit, child: const EngiText('Change email')),
    ],
  );
}
