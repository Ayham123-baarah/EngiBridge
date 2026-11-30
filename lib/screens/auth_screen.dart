import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../design_system/widgets/engi_auth_backdrop.dart';
import '../design_system/widgets/engi_page_scroll.dart';
import '../services/auth_session.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_auth_header.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  static const int _minimumPasswordLength = 8;

  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final AnimationController _turn = AnimationController(
    vsync: this, duration: const Duration(milliseconds: 230),
  );
  bool _switching = false;
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isSignUp = false;
  bool _isLoading = false;
  bool _showPassword = false;
  String? _message;
  bool _messageIsError = true;

  @override
  void dispose() {
    _turn.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool isError = true}) {
    if (mounted) setState(() { _message = message; _messageIsError = isError; });
  }

  Future<void> _submit() async {
    if (_isLoading || _switching || _formKey.currentState?.validate() != true) return;

    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _isLoading = true; _message = null; });
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    try {
      if (_isSignUp) {
        await authSession.signUp(_nameController.text.trim(), email, password);
      } else {
        await authSession.login(email, password);
      }
      // AuthGate reacts to the validated NestJS session.
    } on AccountCreatedButLoginFailedException {
      if (mounted) {
        setState(() {
          _isSignUp = false;
          _formKey = GlobalKey<FormState>();
          _showPassword = false;
          _passwordController.clear();
          _confirmController.clear();
        });
      }
      _showMessage('Account created. Please sign in to continue.', isError: false);
    } on AuthApiException catch (error) {
      _showMessage(error.message);
    } catch (_) {
      _showMessage('Could not connect. Check that the backend is running.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _changeFace() {
    _isSignUp = !_isSignUp;
    _message = null;
    _showPassword = false;
    _passwordController.clear();
    _confirmController.clear();
    // Recreate validation state; retain the typed email when changing modes.
    _formKey = GlobalKey<FormState>();
  }

  Future<void> _switchMode() async {
    if (_isLoading || _switching) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(_changeFace);
      return;
    }
    setState(() => _switching = true);
    try {
      await _turn.forward(from: 0).orCancel;
      if (!mounted) return;
      setState(_changeFace);
      await _turn.reverse().orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Widget _animateCardSize(BuildContext context, Widget child) {
    // A zero-duration AnimatedSize can notify layout listeners synchronously
    // from performLayout. Bypass the animation widget for reduced motion.
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      alignment: Alignment.center,
      child: child,
    );
  }

  InputDecoration _field(String label, IconData icon, {Widget? suffix}) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(12), borderSide: BorderSide(color: color, width: width));
    return InputDecoration(
      labelText: label, prefixIcon: Icon(icon, size: 21), suffixIcon: suffix,
      prefixIconColor: WidgetStateColor.resolveWith((states) => states.contains(WidgetState.error)
        ? scheme.error : states.contains(WidgetState.focused) ? scheme.secondary : scheme.onSurfaceVariant),
      filled: true, fillColor: scheme.brightness == Brightness.light
        ? Color.lerp(scheme.surface, Colors.white, .8) : scheme.surface,
      border: border(scheme.outlineVariant), enabledBorder: border(scheme.outlineVariant),
      focusedBorder: border(scheme.secondary, 1.8), errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 1.8), errorMaxLines: 2,
    );
  }

  Widget _appear(BuildContext context, Widget child) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 360), curve: Curves.easeOutCubic,
      builder: (_, value, child) => Opacity(opacity: value,
        child: Transform.translate(offset: Offset(0, (1 - value) * 14), child: child)),
      child: child);
  }

  Widget _requirements(ColorScheme scheme) => ValueListenableBuilder<TextEditingValue>(
    valueListenable: _passwordController,
    builder: (context, value, _) {
      final rules = [
        (value.text.length >= _minimumPasswordLength, '8 characters'),
        (RegExp(r'[a-zA-Z]').hasMatch(value.text), 'One letter'),
        (RegExp(r'[0-9]').hasMatch(value.text), 'One number'),
      ];
      final count = rules.where((r) => r.$1).length;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          for (var i = 0; i < 3; i++) Expanded(child: Padding(
            padding: EdgeInsets.only(right: i == 2 ? 0 : 5),
            child: Container(height: 4, decoration: BoxDecoration(
              color: i < count ? scheme.secondary : scheme.outlineVariant.withValues(alpha: .45),
              borderRadius: BorderRadius.circular(4))))),
        ]),
        const SizedBox(height: 6),
        Text('$count of 3 requirements met', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 5),
        Wrap(spacing: 12, runSpacing: 4, children: [
          for (final rule in rules) Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(rule.$1 ? Icons.check_circle_outline : Icons.circle_outlined,
              size: 14, color: rule.$1 ? scheme.secondary : scheme.onSurfaceVariant),
            const SizedBox(width: 4),
            Text(rule.$2, style: Theme.of(context).textTheme.bodySmall),
          ]),
        ]),
      ]);
    });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardColor = scheme.brightness == Brightness.light
        ? Color.lerp(scheme.surface, Colors.white, .55)!
        : scheme.surface;
    final switchDisabled = _isLoading || _switching;

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const EngiAuthBackdrop(),
          SafeArea(child: EngiPageScroll(maxWidth: 480, centerVertically: true,
            padding: const EdgeInsets.all(EngiSpace.lg),
            child: _appear(context, AnimatedBuilder(
              animation: _turn,
              builder: (context, child) {
                final progress = Curves.easeInOutCubic.transform(_turn.value);
                final angle = progress * math.pi / 2 * (_isSignUp ? -1 : 1);
                final transform = Matrix4.identity()
                  ..setEntry(3, 2, .0015)
                  ..rotateY(angle);
                return Transform(
                  alignment: Alignment.center,
                  transform: transform,
                  child: child,
                );
              },
              child: AbsorbPointer(
                absorbing: _switching || _isLoading,
                child: ExcludeFocus(
                  excluding: _switching || _isLoading,
                  child: _animateCardSize(context, Card(
                      key: const ValueKey('auth-floating-card'),
                      color: cardColor,
                      elevation: 24,
                      clipBehavior: Clip.antiAlias,
                      shadowColor: EngiColors.primary.withValues(alpha: .50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24),
                        side: BorderSide(color: scheme.surface.withValues(alpha: .95), width: 1.5),
                      ),
                      child: Container(
                        decoration: BoxDecoration(gradient: LinearGradient(
                          begin: Alignment.topLeft, end: Alignment.bottomRight,
                          colors: [scheme.brightness == Brightness.light ? Colors.white : scheme.surface, cardColor])),
                        padding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width < 420 ? 20 : 32, vertical: 24),
                        child: AutofillGroup(
                          child: Form(
                    key: _formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        EngiAuthHeader(isSignUp: _isSignUp),
                        const SizedBox(height: EngiSpace.lg),
                        if (_isSignUp) ...[
                          TextFormField(
                            controller: _nameController,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            decoration: _field('Display name', Icons.person_outline),
                            validator: (value) {
                              final name = value?.trim() ?? '';
                              if (name.length < 2 || name.length > 80) {
                                return 'Enter a name (2–80 characters)';
                              }
                              return null;
                            },
                          ),
                          const SizedBox(height: 16),
                        ],
                        TextFormField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          decoration: _field('Email address', Icons.email_outlined),
                          validator: (value) {
                            final email = value?.trim() ?? '';
                            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(email)) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: _passwordController,
                          obscureText: !_showPassword,
                          textInputAction: _isSignUp ? TextInputAction.next : TextInputAction.done,
                          autofillHints: [
                            _isSignUp
                                ? AutofillHints.newPassword
                                : AutofillHints.password,
                          ],
                          onFieldSubmitted: _isSignUp ? null : (_) => _submit(),
                          decoration: _field('Password', Icons.lock_outline, suffix: IconButton(
                              tooltip: _showPassword
                                  ? 'Hide password'
                                  : 'Show password',
                              icon: Icon(
                                _showPassword
                                    ? Icons.visibility_off_outlined
                                    : Icons.visibility_outlined,
                              ),
                              onPressed: () => setState(
                                () => _showPassword = !_showPassword,
                              ),
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Enter your password';
                            }
                            if (_isSignUp) {
                              if (value.length < _minimumPasswordLength) {
                                return 'Use at least $_minimumPasswordLength characters';
                              }
                              if (!RegExp(r'[a-zA-Z]').hasMatch(value)) {
                                return 'Include at least one letter (A-Z)';
                              }
                              if (!RegExp(r'[0-9]').hasMatch(value)) {
                                return 'Include at least one number (0-9)';
                              }
                            }
                            return null;
                          },
                        ),
                        if (_isSignUp) ...[
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _confirmController,
                            obscureText: !_showPassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: _field('Confirm password', Icons.verified_user_outlined),
                            validator: (value) {
                              if (value != _passwordController.text) {
                                return 'Passwords do not match';
                              }
                              return null;
                            },
                          ),
                        ],
                        if (_isSignUp) ...[
                          const SizedBox(height: 8),
                          _requirements(scheme),
                        ],
                        if (_message != null) ...[
                          const SizedBox(height: 12),
                          Semantics(liveRegion: true, child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (_messageIsError ? scheme.error : scheme.secondary).withValues(alpha: .08),
                              borderRadius: BorderRadius.circular(10)),
                            child: Text(_message!, style: TextStyle(
                              color: _messageIsError ? scheme.error : scheme.secondary)))),
                        ],
                        const SizedBox(height: 22),
                        FilledButton(
                          onPressed: _isLoading ? null : _submit,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: EngiColors.accent,
                            foregroundColor: EngiColors.accentInk,
                            minimumSize: const Size(0, 52),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _isLoading
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: EngiColors.accentInk,
                                  ),
                                )
                              : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                                  Text(_isSignUp ? 'Create account' : 'Sign in'),
                                  const SizedBox(width: 8), const Icon(Icons.arrow_forward, size: 18),
                                ]),
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: switchDisabled ? null : _switchMode,
                          child: Text.rich(
                            TextSpan(
                              text: _isSignUp
                                  ? 'Already have an account? '
                                  : 'New to EngiBridge? ',
                              style: TextStyle(
                                color: switchDisabled
                                    ? scheme.onSurface.withValues(alpha: .38)
                                    : scheme.onSurfaceVariant,
                              ),
                              children: [
                                TextSpan(
                                  text: _isSignUp ? 'Sign in' : 'Create an account',
                                  style: TextStyle(
                                    color: switchDisabled
                                        ? scheme.onSurface.withValues(alpha: .38)
                                        : scheme.secondary,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ))),
        ],
      ),
    );
  }
}
