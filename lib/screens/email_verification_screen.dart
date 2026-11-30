import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_auth_backdrop.dart';
import '../services/auth_session.dart';

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({super.key, required this.session});

  final AuthSession session;

  @override
  State<EmailVerificationScreen> createState() => _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final _code = TextEditingController();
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

  bool get _expired => _challenge != null &&
      !_challenge!.expiresAt.isAfter(DateTime.now());

  @override
  void dispose() {
    _timer?.cancel();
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

  Future<void> _confirm() async {
    final challenge = _challenge;
    if (_busy || _locked || _expired || challenge == null || _code.text.length != 6) return;
    setState(() { _busy = true; _message = null; });
    try {
      await widget.session.confirmVerificationCode(challenge.id, _code.text);
      if (mounted) setState(() { _message = 'Email verified. Please sign in again.'; _error = false; });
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final canVerify = !_busy && !_locked && !_expired &&
        _challenge != null && _code.text.length == 6;
    final card = Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: scheme.brightness == Brightness.light
            ? Color.lerp(scheme.surface, Colors.white, .67) : scheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .23),
            blurRadius: 36, offset: const Offset(0, 16))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('EngiBridge', textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(fontFamily: 'EngiSerif', color: scheme.primary)),
          const SizedBox(height: 30),
          Center(child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(color: scheme.secondary.withValues(alpha: .10), shape: BoxShape.circle),
            child: Icon(Icons.mark_email_read_outlined, size: 36, color: scheme.secondary),
          )),
          const SizedBox(height: 20),
          Text('Verify your email', textAlign: TextAlign.center,
            style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, color: scheme.primary)),
          const SizedBox(height: 10),
          Text(_challenge == null
              ? 'Request a six-digit code to verify your email address.'
              : 'Enter the six-digit code sent to your email address.',
            textAlign: TextAlign.center, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
          const SizedBox(height: 10),
          Text(widget.session.user?.email ?? '', textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 24),
          if (_challenge != null) ...[
            TextField(
              key: const ValueKey('verification-code'),
              controller: _code,
              enabled: !_busy && !_locked && !_expired,
              keyboardType: TextInputType.number,
              textDirection: TextDirection.ltr,
              textAlign: TextAlign.center,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              style: const TextStyle(fontSize: 28, letterSpacing: 10, fontWeight: FontWeight.w600),
              decoration: const InputDecoration(hintText: '000000', labelText: 'Verification code'),
              onChanged: (_) => setState(() {}),
              onSubmitted: (_) => _confirm(),
            ),
            const SizedBox(height: 8),
            Text(_expired ? 'Code expired. Request a new one.' : 'Codes expire after 10 minutes.',
              textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
            const SizedBox(height: 18),
          ],
          if (_message != null) ...[
            Semantics(liveRegion: true, child: Text(_message!, textAlign: TextAlign.center,
              style: TextStyle(color: _error ? scheme.error : scheme.secondary))),
            const SizedBox(height: 14),
          ],
          FilledButton(
            onPressed: _challenge == null ? (_busy || _wait > 0 ? null : _send) : (canVerify ? _confirm : null),
            style: FilledButton.styleFrom(backgroundColor: EngiColors.accent,
              foregroundColor: EngiColors.accentInk, minimumSize: const Size(0, 52)),
            child: _busy
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_challenge == null ? 'Send verification code' : 'Verify email'),
          ),
          if (_challenge != null || _wait > 0)
            TextButton(onPressed: _busy || _wait > 0 ? null : _send,
              child: Text(_wait > 0 ? 'Resend code in ${_wait}s' : 'Resend code')),
          const SizedBox(height: 12),
          const Divider(),
          TextButton(onPressed: _busy ? null : () async {
            await widget.session.signOut();
          }, child: const Text('Back to sign in')),
        ],
      ),
    );
    return Scaffold(body: Stack(fit: StackFit.expand, children: [
      const EngiAuthBackdrop(),
      SafeArea(child: Center(child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 470),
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
