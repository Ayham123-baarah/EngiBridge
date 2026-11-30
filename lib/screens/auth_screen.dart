import 'package:flutter/material.dart';
import '../design_system/widgets/engi_auth_backdrop.dart';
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
  late final AnimationController _transition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 180),
    value: 1,
  );
  bool _switching = false;
  bool _submitted = false;
  bool _showConfirmPassword = false;
  final _cardScroll = ScrollController();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isSignUp = false;
  bool _isLoading = false;
  bool _showPassword = false;
  bool _submitHovered = false;
  bool _switchHovered = false;
  String? _message;
  bool _messageIsError = true;

  @override
  void dispose() {
    _transition.dispose();
    _cardScroll.dispose();
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool isError = true}) {
    if (mounted) setState(() { _message = message; _messageIsError = isError; });
  }

  String? _registrationError(String label) {
    switch (label) {
      case 'Display name':
        final name = _nameController.text.trim();
        return name.length < 2 || name.length > 80
            ? 'Enter a name (2–80 characters)' : null;
      case 'Email address':
        return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+
    if (_isLoading || _switching) return;
    setState(() {
      _submitted = true;
      _message = null;
    });
    final valid = _isSignUp
        ? !['Display name', 'Email address', 'Password', 'Confirm password']
            .any((label) => _registrationError(label) != null)
        : _formKey.currentState?.validate() == true;
    if (!valid) {
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_cardScroll.hasClients) return;
        _cardScroll.jumpTo(0);
      });
      return;
    }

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
          _submitted = false;
          _showConfirmPassword = false;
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
    _submitHovered = false;
    _switchHovered = false;
    _submitted = false;
    _showConfirmPassword = false;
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
      if (_cardScroll.hasClients) _cardScroll.jumpTo(0);
      return;
    }
    setState(() => _switching = true);
    try {
      // Move the current form out before replacing its fields.
      await _transition.reverse().orCancel;
      if (!mounted) return;
      setState(_changeFace);
      if (_cardScroll.hasClients) _cardScroll.jumpTo(0);
      // The new form enters from the opposite side inside the fixed-size card.
      await _transition.forward().orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  InputDecoration _field(String label, IconData icon, {Widget? suffix}) {
    final scheme = Theme.of(context).colorScheme;
    final invalid = _isSignUp && _submitted && _registrationError(label) != null;
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: color, width: width));
    return InputDecoration(
      isDense: true,
      hintText: switch (label) {
        'Email address' => 'you@example.com',
        'Password' => 'Enter your password',
        'Confirm password' => 'Repeat your password',
        _ => 'Enter your name',
      },
      prefixIcon: Icon(icon, size: 21), suffixIcon: suffix,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: _isSignUp ? 8 : 16),
      prefixIconConstraints: BoxConstraints(minWidth: 44, minHeight: _isSignUp ? 40 : 52),
      suffixIconConstraints: BoxConstraints(minWidth: 44, minHeight: _isSignUp ? 40 : 52),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: .75), fontSize: 15),
      prefixIconColor: WidgetStateColor.resolveWith((states) => (invalid || states.contains(WidgetState.error))
        ? scheme.error : states.contains(WidgetState.focused) ? scheme.secondary : scheme.onSurfaceVariant),
      filled: true, fillColor: scheme.brightness == Brightness.light
        ? Color.lerp(scheme.surface, Colors.white, .8) : scheme.surface,
      border: border(invalid ? scheme.error : scheme.outlineVariant),
      enabledBorder: border(invalid ? scheme.error : scheme.outlineVariant),
      focusedBorder: border(invalid ? scheme.error : scheme.secondary, 1.8), errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 1.8), errorMaxLines: 2,
      errorStyle: const TextStyle(fontSize: 11.5, height: 1.2),
    );
  }

  Widget _labeledField(String label, Widget field) {
    final theme = Theme.of(context);
    final error = _isSignUp && _submitted ? _registrationError(label) : null;
    final labelWidget = Text(label, textAlign: TextAlign.left,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.primary,
        fontSize: _isSignUp ? 14 : 16,
        fontWeight: FontWeight.w600,
      ));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_isSignUp)
          Row(
            children: [
              labelWidget,
              if (error != null) ...[
                const SizedBox(width: 8),
                Expanded(child: Semantics(
                  liveRegion: true,
                  child: FittedBox(
                    alignment: Alignment.centerRight,
                    fit: BoxFit.scaleDown,
                    child: Text(error, style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error, fontSize: 11,
                    )),
                  ),
                )),
              ],
            ],
          )
        else
          labelWidget,
        SizedBox(height: _isSignUp ? 3 : 5),
        Semantics(label: label, child: Directionality(
          textDirection: TextDirection.ltr, child: field,
        )),
      ],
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
        const SizedBox(height: 4),
        Text('$count of 3 requirements met', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 3),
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
        ? Color.lerp(scheme.surface, Colors.white, .67)!
        : scheme.surface;
    final switchDisabled = _isLoading || _switching;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
                        EngiAuthHeader(isSignUp: _isSignUp),
                        Padding(
                          padding: EdgeInsets.only(top: _isSignUp ? 8 : 22, bottom: _isSignUp ? 8 : 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                        if (_isSignUp) ...[
                          _labeledField('Display name', TextFormField(
                            key: const ValueKey('auth-name'),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            controller: _nameController,
                            onChanged: _fieldChanged,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            decoration: _field('Display name', Icons.person_outline),
                            validator: _isSignUp ? null : (value) {
                              final name = value?.trim() ?? '';
                              if (name.length < 2 || name.length > 80) {
                                return 'Enter a name (2–80 characters)';
                              }
                              return null;
                            },
                          )),
                          SizedBox(height: _isSignUp ? 6 : 20),
                        ],
                        _labeledField('Email address', TextFormField(
                          key: const ValueKey('auth-email'),
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          controller: _emailController,
                            onChanged: _fieldChanged,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.email],
                          decoration: _field('Email address', Icons.email_outlined),
                          validator: _isSignUp ? null : (value) {
                            final email = value?.trim() ?? '';
                            if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                                .hasMatch(email)) {
                              return 'Enter a valid email address';
                            }
                            return null;
                          },
                        )),
                        SizedBox(height: _isSignUp ? 6 : 20),
                        _labeledField('Password', TextFormField(
                          key: const ValueKey('auth-password'),
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          controller: _passwordController,
                            onChanged: _fieldChanged,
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
                          validator: _isSignUp ? null : (value) {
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
                        )),
                        if (_isSignUp) ...[
                          const SizedBox(height: 6),
                          _labeledField('Confirm password', TextFormField(
                            key: const ValueKey('auth-confirm'),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            controller: _confirmController,
                            onChanged: _fieldChanged,
                            obscureText: !_showConfirmPassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: _field('Confirm password', Icons.verified_user_outlined,
                              suffix: IconButton(
                                tooltip: _showConfirmPassword ? 'Hide confirmation' : 'Show confirmation',
                                icon: Icon(_showConfirmPassword
                                    ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                                onPressed: () => setState(() => _showConfirmPassword = !_showConfirmPassword),
                              )),
                            validator: _isSignUp ? null : (value) {
                              if (value != _passwordController.text) {
                                return 'Passwords do not match';
                              }
                              return null;
                            },
                          )),
                          const SizedBox(height: 6),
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
                            ],
                          ),
                        ),

      ],
    );
    final actions = Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                        AnimatedScale(
                          key: const ValueKey('auth-submit-scale'),
                          scale: !switchDisabled && _submitHovered && !reduceMotion ? 1.015 : 1,
                          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          child: FilledButton(
                          onHover: (hovered) => setState(() => _submitHovered = hovered),
                          onPressed: switchDisabled ? null : _submit,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: EngiColors.accent,
                            foregroundColor: EngiColors.accentInk,
                            minimumSize: Size(0, _isSignUp ? 48 : 58),
                            textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            shadowColor: EngiColors.accentDark.withValues(alpha: .45),
                            animationDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
                          ).copyWith(
                            elevation: WidgetStateProperty.resolveWith<double>((states) =>
                              states.contains(WidgetState.disabled) ? 0 :
                              states.contains(WidgetState.hovered) ? 5 : 0),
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
                                  const SizedBox(width: 10), const Icon(Icons.arrow_forward, size: 18),
                                ]),
                        )),
                        SizedBox(height: _isSignUp ? 5 : 20),
                        Divider(height: _isSignUp ? 10 : 16, color: scheme.outlineVariant.withValues(alpha: .65)),
                        if (!_isSignUp) const SizedBox(height: 24),
                        TextButton(
                          onHover: (hovered) => setState(() => _switchHovered = hovered),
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
                                    decoration: !switchDisabled && _switchHovered
                                        ? TextDecoration.underline : TextDecoration.none,
                                    decorationColor: scheme.secondary,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                          ],
                        );

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const EngiAuthBackdrop(),
          SafeArea(
            child: LayoutBuilder(builder: (context, viewport) {
              final compact = viewport.maxWidth < 420 || viewport.maxHeight < 700;
              final inset = compact ? 12.0 : 24.0;
              final verticalPadding = compact ? 16.0 : 22.0;
              final horizontalPadding = viewport.maxWidth < 420 ? 20.0 : 25.0;
              final cardHeight = (viewport.maxHeight - inset * 2).clamp(0.0, 700.0).toDouble();

              Widget scrollContent(Widget content) => ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: Scrollbar(
                  controller: _cardScroll,
                  scrollbarOrientation: ScrollbarOrientation.right,
                  child: SingleChildScrollView(
                    key: const ValueKey('auth-card-scroll'),
                    controller: _cardScroll,
                    primary: false,
                    padding: EdgeInsets.symmetric(
                      horizontal: horizontalPadding, vertical: verticalPadding,
                    ),
                    child: content,
                  ),
                ),
              );

              return Padding(
                padding: EdgeInsets.all(inset),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 470),
                    child: SizedBox(
                      width: double.infinity,
                      height: cardHeight,
                      child: _appear(context, AbsorbPointer(
                        absorbing: switchDisabled,
                        child: ExcludeFocus(
                          excluding: switchDisabled,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(color: Colors.black.withValues(alpha: .39), blurRadius: 48, spreadRadius: 4, offset: const Offset(0, 22)),
                                BoxShadow(color: EngiColors.primary.withValues(alpha: .26), blurRadius: 16, offset: const Offset(0, 5)),
                              ],
                            ),
                            child: Card(
                              key: const ValueKey('auth-floating-card'),
                              margin: EdgeInsets.zero,
                              color: cardColor,
                              elevation: 0,
                              clipBehavior: Clip.antiAlias,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                                side: BorderSide(color: scheme.surface.withValues(alpha: .95), width: 1.5),
                              ),
                              child: ColoredBox(
                                color: cardColor,
                                child: AutofillGroup(
                                  child: Form(
                                    key: _formKey,
                                    autovalidateMode: _submitted
                                        ? AutovalidateMode.onUserInteraction
                                        : AutovalidateMode.disabled,
                                    child: AnimatedBuilder(
                                      animation: _transition,
                                      builder: (context, child) {
                                        final progress = Curves.easeInOutCubic.transform(_transition.value);
                                        final direction = _isSignUp ? 1.0 : -1.0;
                                        return Opacity(
                                          key: const ValueKey('auth-form-transition'),
                                          opacity: progress,
                                          child: Transform.translate(
                                            key: const ValueKey('auth-form-slide'),
                                            offset: Offset(direction * (1 - progress) * 36, 0),
                                            child: child,
                                          ),
                                        );
                                      },
                                      child: _isSignUp
                                          ? Padding(
                                              padding: EdgeInsets.symmetric(
                                                horizontal: horizontalPadding,
                                                vertical: verticalPadding,
                                              ),
                                              child: LayoutBuilder(
                                                builder: (context, available) => FittedBox(
                                                  key: const ValueKey('auth-registration-fit'),
                                                  alignment: Alignment.topCenter,
                                                  fit: BoxFit.scaleDown,
                                                  child: SizedBox(
                                                    width: available.maxWidth,
                                                    child: ConstrainedBox(
                                                      constraints: BoxConstraints(minHeight: available.maxHeight),
                                                      child: Column(
                                                        mainAxisSize: MainAxisSize.min,
                                                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                                        children: [fields, actions],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            )
                                          : scrollContent(Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment: CrossAxisAlignment.stretch,
                                              children: [fields, actions],
                                            )),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
)
            .hasMatch(_emailController.text.trim()) ? null : 'Enter a valid email address';
      case 'Password':
        final password = _passwordController.text;
        if (password.isEmpty) return 'Enter your password';
        if (password.length < _minimumPasswordLength) return 'Use at least 8 characters';
        if (!RegExp(r'[a-zA-Z]').hasMatch(password)) return 'Include at least one letter (A-Z)';
        if (!RegExp(r'[0-9]').hasMatch(password)) return 'Include at least one number (0-9)';
        return null;
      case 'Confirm password':
        if (_confirmController.text.isEmpty) return 'Confirm your password';
        return _confirmController.text == _passwordController.text
            ? null : 'Passwords do not match';
      default:
        return null;
    }
  }

  void _fieldChanged(String _) {
    if (_isSignUp && _submitted) setState(() {});
  }

  Future<void> _submit() async {
    if (_isLoading || _switching) return;
    setState(() {
      _submitted = true;
      _message = null;
    });
    if (_formKey.currentState?.validate() != true) {
      FocusManager.instance.primaryFocus?.unfocus();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_cardScroll.hasClients) return;
        _cardScroll.jumpTo(0);
      });
      return;
    }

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
          _submitted = false;
          _showConfirmPassword = false;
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
    _submitHovered = false;
    _switchHovered = false;
    _submitted = false;
    _showConfirmPassword = false;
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
      if (_cardScroll.hasClients) _cardScroll.jumpTo(0);
      return;
    }
    setState(() => _switching = true);
    try {
      // Move the current form out before replacing its fields.
      await _transition.reverse().orCancel;
      if (!mounted) return;
      setState(_changeFace);
      if (_cardScroll.hasClients) _cardScroll.jumpTo(0);
      // The new form enters from the opposite side inside the fixed-size card.
      await _transition.forward().orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  InputDecoration _field(String label, IconData icon, {Widget? suffix}) {
    final scheme = Theme.of(context).colorScheme;
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: color, width: width));
    return InputDecoration(
      isDense: true,
      hintText: switch (label) {
        'Email address' => 'you@example.com',
        'Password' => 'Enter your password',
        'Confirm password' => 'Repeat your password',
        _ => 'Enter your name',
      },
      prefixIcon: Icon(icon, size: 21), suffixIcon: suffix,
      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: _isSignUp ? 8 : 16),
      prefixIconConstraints: BoxConstraints(minWidth: 44, minHeight: _isSignUp ? 40 : 52),
      suffixIconConstraints: BoxConstraints(minWidth: 44, minHeight: _isSignUp ? 40 : 52),
      hintStyle: TextStyle(color: scheme.onSurfaceVariant.withValues(alpha: .75), fontSize: 15),
      prefixIconColor: WidgetStateColor.resolveWith((states) => states.contains(WidgetState.error)
        ? scheme.error : states.contains(WidgetState.focused) ? scheme.secondary : scheme.onSurfaceVariant),
      filled: true, fillColor: scheme.brightness == Brightness.light
        ? Color.lerp(scheme.surface, Colors.white, .8) : scheme.surface,
      border: border(scheme.outlineVariant), enabledBorder: border(scheme.outlineVariant),
      focusedBorder: border(scheme.secondary, 1.8), errorBorder: border(scheme.error),
      focusedErrorBorder: border(scheme.error, 1.8), errorMaxLines: 2,
      errorStyle: const TextStyle(fontSize: 11.5, height: 1.2),
    );
  }

  Widget _labeledField(String label, Widget field) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, textAlign: TextAlign.left,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: Theme.of(context).colorScheme.primary,
            fontSize: _isSignUp ? 14 : 16,
            fontWeight: FontWeight.w600,
          )),
        SizedBox(height: _isSignUp ? 3 : 5),
        Semantics(label: label, child: Directionality(
          textDirection: TextDirection.ltr, child: field,
        )),
      ],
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
        const SizedBox(height: 4),
        Text('$count of 3 requirements met', style: Theme.of(context).textTheme.bodySmall),
        const SizedBox(height: 3),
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
        ? Color.lerp(scheme.surface, Colors.white, .67)!
        : scheme.surface;
    final switchDisabled = _isLoading || _switching;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
                        EngiAuthHeader(isSignUp: _isSignUp),
                        Padding(
                          padding: EdgeInsets.only(top: _isSignUp ? 8 : 22, bottom: _isSignUp ? 8 : 24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                        if (_isSignUp) ...[
                          _labeledField('Display name', TextFormField(
                            key: const ValueKey('auth-name'),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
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
                          )),
                          SizedBox(height: _isSignUp ? 6 : 20),
                        ],
                        _labeledField('Email address', TextFormField(
                          key: const ValueKey('auth-email'),
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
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
                        )),
                        SizedBox(height: _isSignUp ? 6 : 20),
                        _labeledField('Password', TextFormField(
                          key: const ValueKey('auth-password'),
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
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
                        )),
                        if (_isSignUp) ...[
                          const SizedBox(height: 6),
                          _labeledField('Confirm password', TextFormField(
                            key: const ValueKey('auth-confirm'),
                            textDirection: TextDirection.ltr,
                            textAlign: TextAlign.left,
                            controller: _confirmController,
                            obscureText: !_showConfirmPassword,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submit(),
                            decoration: _field('Confirm password', Icons.verified_user_outlined,
                              suffix: IconButton(
                                tooltip: _showConfirmPassword ? 'Hide confirmation' : 'Show confirmation',
                                icon: Icon(_showConfirmPassword
                                    ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                                onPressed: () => setState(() => _showConfirmPassword = !_showConfirmPassword),
                              )),
                            validator: (value) {
                              if (value != _passwordController.text) {
                                return 'Passwords do not match';
                              }
                              return null;
                            },
                          )),
                          const SizedBox(height: 6),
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
                            ],
                          ),
                        ),

      ],
    );
    final actions = Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                        AnimatedScale(
                          key: const ValueKey('auth-submit-scale'),
                          scale: !switchDisabled && _submitHovered && !reduceMotion ? 1.015 : 1,
                          duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
                          curve: Curves.easeOutCubic,
                          child: FilledButton(
                          onHover: (hovered) => setState(() => _submitHovered = hovered),
                          onPressed: switchDisabled ? null : _submit,
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: EngiColors.accent,
                            foregroundColor: EngiColors.accentInk,
                            minimumSize: Size(0, _isSignUp ? 48 : 58),
                            textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
                            shadowColor: EngiColors.accentDark.withValues(alpha: .45),
                            animationDuration: reduceMotion ? Duration.zero : const Duration(milliseconds: 160),
                          ).copyWith(
                            elevation: WidgetStateProperty.resolveWith<double>((states) =>
                              states.contains(WidgetState.disabled) ? 0 :
                              states.contains(WidgetState.hovered) ? 5 : 0),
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
                                  const SizedBox(width: 10), const Icon(Icons.arrow_forward, size: 18),
                                ]),
                        )),
                        SizedBox(height: _isSignUp ? 5 : 20),
                        Divider(height: _isSignUp ? 10 : 16, color: scheme.outlineVariant.withValues(alpha: .65)),
                        if (!_isSignUp) const SizedBox(height: 24),
                        TextButton(
                          onHover: (hovered) => setState(() => _switchHovered = hovered),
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
                                    decoration: !switchDisabled && _switchHovered
                                        ? TextDecoration.underline : TextDecoration.none,
                                    decorationColor: scheme.secondary,
                                  ),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                          ],
                        );

    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const EngiAuthBackdrop(),
          SafeArea(
            child: LayoutBuilder(builder: (context, viewport) {
              final compact = viewport.maxWidth < 420 || viewport.maxHeight < 700;
              final inset = compact ? 12.0 : 24.0;
              final verticalPadding = compact ? 16.0 : 22.0;
              final horizontalPadding = viewport.maxWidth < 420 ? 20.0 : 25.0;
              final cardHeight = (viewport.maxHeight - inset * 2).clamp(0.0, 700.0).toDouble();

              // Keep registration actions accessible when inline errors expand
              // the form. Very short viewports (e.g. a mobile keyboard) scroll
              // the entire card instead of leaving too little room for fields.
              final pinActions = _isSignUp && cardHeight >= 420;
              Widget scrollContent(Widget content) => ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: Scrollbar(
                  controller: _cardScroll,
                  scrollbarOrientation: ScrollbarOrientation.right,
                  child: SingleChildScrollView(
                    key: const ValueKey('auth-card-scroll'),
                    controller: _cardScroll,
                    primary: false,
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding, verticalPadding, horizontalPadding,
                      pinActions ? 8 : verticalPadding,
                    ),
                    child: content,
                  ),
                ),
              );

              return Padding(
                padding: EdgeInsets.all(inset),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 470),
                    child: SizedBox(
                      width: double.infinity,
                      height: cardHeight,
                      child: _appear(context, AbsorbPointer(
                        absorbing: switchDisabled,
                        child: ExcludeFocus(
                          excluding: switchDisabled,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(color: Colors.black.withValues(alpha: .39), blurRadius: 48, spreadRadius: 4, offset: const Offset(0, 22)),
                                BoxShadow(color: EngiColors.primary.withValues(alpha: .26), blurRadius: 16, offset: const Offset(0, 5)),
                              ],
                            ),
                            child: Card(
                              key: const ValueKey('auth-floating-card'),
                              margin: EdgeInsets.zero,
                              color: cardColor,
                              elevation: 0,
                              clipBehavior: Clip.antiAlias,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24),
                                side: BorderSide(color: scheme.surface.withValues(alpha: .95), width: 1.5),
                              ),
                              child: ColoredBox(
                                color: cardColor,
                                child: AutofillGroup(
                                  child: Form(
                                    key: _formKey,
                                    autovalidateMode: _submitted
                                        ? AutovalidateMode.onUserInteraction
                                        : AutovalidateMode.disabled,
                                    child: AnimatedBuilder(
                                      animation: _transition,
                                      builder: (context, child) {
                                        final progress = Curves.easeInOutCubic.transform(_transition.value);
                                        final direction = _isSignUp ? 1.0 : -1.0;
                                        return Opacity(
                                          key: const ValueKey('auth-form-transition'),
                                          opacity: progress,
                                          child: Transform.translate(
                                            key: const ValueKey('auth-form-slide'),
                                            offset: Offset(direction * (1 - progress) * 36, 0),
                                            child: child,
                                          ),
                                        );
                                      },
                                      child: pinActions
                                          ? Column(
                                              children: [
                                                Expanded(child: scrollContent(fields)),
                                                Padding(
                                                  padding: EdgeInsets.fromLTRB(horizontalPadding, 4, horizontalPadding, verticalPadding),
                                                  child: actions,
                                                ),
                                              ],
                                            )
                                          : scrollContent(Column(
                                              mainAxisSize: MainAxisSize.min,
                                              crossAxisAlignment: CrossAxisAlignment.stretch,
                                              children: [fields, actions],
                                            )),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      )),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}
