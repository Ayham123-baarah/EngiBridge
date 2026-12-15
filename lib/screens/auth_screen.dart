import '../l10n/engi_localization.dart';
import '../services/app_preferences.dart';
import 'dart:math' as math;
import 'dart:async';
import 'auth_policy_dialog.dart';

import 'package:flutter/material.dart';
import '../design_system/widgets/engi_auth_backdrop.dart';
import '../services/auth_session.dart';
import 'password_reset_screen.dart';

import '../design_system/design_tokens.dart';
import '../design_system/widgets/engi_auth_header.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.initialEmail, this.initialNotice});
  final String? initialEmail, initialNotice;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with SingleTickerProviderStateMixin {
  static const int _minimumPasswordLength = 8;

  GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  late final AnimationController _transition = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: 1,
  )..addListener(_onFlipTick);
  bool _switching = false;
  bool _flipForward = true;
  bool _submitted = false;
  bool _showConfirmPassword = false;
  final _nameController = TextEditingController();
  final _usernameController = TextEditingController();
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
  bool _rememberMe = false, _acceptedPolicies = false;
  Timer? _usernameTimer;
  int _usernameVersion = 0;
  String? _usernameStatus;
  bool _usernameTaken = false;

  @override
  void initState() {
    super.initState();
    _emailController.text = widget.initialEmail ?? '';
    _message = widget.initialNotice;
    _messageIsError = false;
  }

  @override
  void dispose() {
    _usernameTimer?.cancel();
    _transition.dispose();
    _nameController.dispose();
    _usernameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _showMessage(String message, {bool isError = true}) {
    if (mounted) setState(() { _message = message; _messageIsError = isError; });
  }

  String? _validationError(String label) {
    switch (label) {
      case 'Display name':
        final name = _nameController.text.trim();
        return name.length < 2 || name.length > 80
            ? 'Enter a name (2–80 characters)' : null;
      case 'Username':
        if (_usernameController.text.trim().isEmpty) return null;
        return RegExp(r'^[A-Za-z0-9][A-Za-z0-9._]{2,39}$').hasMatch(_usernameController.text.trim())
            ? null : '3–40 letters, numbers, dots or underscores';
      case 'Email or username':
        final identifier = _emailController.text.trim();
        if (identifier.length <= 254 && (RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(identifier) ||
            RegExp(r'^@?[A-Za-z0-9][A-Za-z0-9._]{2,39}$').hasMatch(identifier))) return null;
        return 'Enter a valid email or username';
      case 'Email address':
        if (_emailController.text.trim().length > 254) return 'Enter a valid email address';
        return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
            .hasMatch(_emailController.text.trim()) ? null : 'Enter a valid email address';
      case 'Password':
        final password = _passwordController.text;
        if (password.isEmpty) return 'Enter your password';
        if (!_isSignUp) return null;
        if (password.length < _minimumPasswordLength) return 'Use at least 8 characters';
        if (password.length > 128) return 'Use at most 128 characters';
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
    if (_submitted) setState(() {});
  }

  void _usernameChanged(String value) {
    _usernameTimer?.cancel();
    final version = ++_usernameVersion;
    final username = value.trim();
    final valid = username.isNotEmpty && _validationError('Username') == null;
    setState(() {
      _usernameTaken = false;
      _usernameStatus = valid ? 'Checking username…' : null;
    });
    if (!valid) return;
    _usernameTimer = Timer(const Duration(milliseconds: 450), () async {
      String status;
      bool taken = false;
      try {
        final available = await authSession.usernameAvailable(username.toLowerCase());
        taken = !available;
        status = available ? 'Username is available' : 'Username is already taken';
      } catch (_) {
        status = 'Checked when you create account';
      }
      if (!mounted || version != _usernameVersion || !_isSignUp) return;
      setState(() { _usernameStatus = status; _usernameTaken = taken; });
    });
  }

  Future<void> _submit() async {
    if (_isLoading || _switching) return;
    setState(() {
      _submitted = true;
      _message = null;
    });
    final labels = [_isSignUp ? 'Email address' : 'Email or username', 'Password', if (_isSignUp) ...['Display name', 'Username', 'Confirm password']];
    final valid = !labels.any((label) => _validationError(label) != null);
    if (!valid) {
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }

    if (_isSignUp && (_usernameTaken || !_acceptedPolicies)) {
      _showMessage(_usernameTaken ? 'Username is already taken' : 'Accept the terms and privacy policy to continue.');
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _isLoading = true; _message = null; });
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    try {
      if (_isSignUp) {
        await authSession.signUp(_nameController.text.trim(), email, password,
          username: _usernameController.text.trim().isEmpty
            ? null : _usernameController.text.trim().toLowerCase());
      } else {
        await authSession.login(email, password, rememberMe: _rememberMe);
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
      _showMessage(error.statusCode == 429 ? 'Too many requests. Please try again later' : error.message);
    } catch (_) {
      _showMessage('Could not connect. Check your connection and try again.');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _forgotPassword() async {
    if (_isLoading || _switching || _isSignUp) return;
    FocusManager.instance.primaryFocus?.unfocus();
    _passwordController.clear();
    final email = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => PasswordResetScreen(
        session: authSession, initialEmail: _emailController.text.trim().contains('@') && !_emailController.text.trim().startsWith('@') ? _emailController.text.trim() : '',
      ),
    ));
    if (!mounted || email == null) return;
    setState(() {
      _emailController.text = email;
      _submitted = false;
      _message = 'Password reset successfully. Sign in with your new password.';
      _messageIsError = false;
    });
  }

  void _changeFace() {
    _isSignUp = !_isSignUp;
    _usernameTimer?.cancel();
    _usernameVersion++;
    _usernameStatus = null;
    _usernameTaken = false;
    _acceptedPolicies = false;
    if (!_isSignUp) _usernameController.clear();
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

  void _onFlipTick() {
    if (_switching && _transition.value >= .5 && _isSignUp != _flipForward) {
      setState(_changeFace);
    }
  }

  Future<void> _switchMode() async {
    if (_isLoading || _switching) return;
    FocusManager.instance.primaryFocus?.unfocus();
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(_changeFace);
      return;
    }
    setState(() {
      _switching = true;
      _flipForward = !_isSignUp;
      _transition.value = 0;
    });
    try {
      // One uninterrupted timeline; swap the face on the crossing frame.
      await _transition.animateTo(1, curve: Curves.easeInOutSine).orCancel;
    } on TickerCanceled {
      return;
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  InputDecoration _field(String label, IconData icon, {Widget? suffix}) {
    final scheme = Theme.of(context).colorScheme;
    final invalid = (_submitted && _validationError(label) != null) || (label == 'Username' && _usernameTaken);
    OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(9), borderSide: BorderSide(color: color, width: width));
    return InputDecoration(
      isDense: true,
      hintText: context.tr(switch (label) {
        'Email address' => 'you@example.com',
        'Email or username' => 'Email or username',
        'Password' => 'Enter your password',
        'Confirm password' => 'Repeat your password',
        _ => 'Enter your name',
      }),
      prefixIcon: Icon(icon, size: 20), suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      prefixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 46),
      suffixIconConstraints: const BoxConstraints(minWidth: 44, minHeight: 46),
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

  Widget _labeledField(String label, Widget field, {bool showUsernameStatus = true}) {
    final theme = Theme.of(context);
    final error = _submitted ? _validationError(label) : null;
    final labelWidget = EngiText(label, textAlign: TextAlign.start,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.primary,
        fontSize: 15,
        fontWeight: FontWeight.w600,
      ));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
            children: [
              labelWidget,
              if (showUsernameStatus && label == 'Username' && error == null && _usernameStatus != null) ...[
                const SizedBox(width: 8),
                Expanded(child: EngiText(_usernameStatus!, textAlign: TextAlign.end, maxLines: 1,
                  style: theme.textTheme.bodySmall?.copyWith(fontSize: 11,
                    color: _usernameTaken ? theme.colorScheme.error : theme.colorScheme.secondary))),
              ],
              if (error != null) ...[
                const SizedBox(width: 8),
                Expanded(child: Semantics(
                  liveRegion: true,
                  child: FittedBox(
                    alignment: AlignmentDirectional.centerEnd,
                    fit: BoxFit.scaleDown,
                    child: EngiText(error, style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error, fontSize: 11,
                    )),
                  ),
                )),
              ],
            ],
          ),
        const SizedBox(height: 4),
        Semantics(label: context.tr(label), child: field),
      ],
    );
  }

  Widget _flipCard(Widget child) {
    return AnimatedBuilder(
      animation: _transition,
      child: child,
      builder: (context, child) {
        final progress = _transition.value;
        // Keep a narrow visible face at the midpoint instead of collapsing
        // to a hairline. The opposite face then opens without a pause.
        final halfTurn = progress <= .5 ? progress : progress - 1;
        final direction = _flipForward ? 1.0 : -1.0;
        const maxAngle = math.pi * 80 / 180;
        final angle = direction * 2 * maxAngle * halfTurn;
        final matrix = Matrix4.identity()
          ..setEntry(3, 2, .0008)
          ..rotateY(angle);
        return Transform(
          key: const ValueKey('auth-card-flip'),
          alignment: Alignment.center,
          transform: matrix,
          child: child,
        );
      },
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
      final password = value.text;
      final rules = [
        (password.length >= 8 && password.length <= 128, '8–128 characters'),
        (RegExp(r'[a-zA-Z]').hasMatch(password), 'One letter'),
        (RegExp(r'[0-9]').hasMatch(password), 'One number'),
      ];
      final valid = rules.every((rule) => rule.$1);
      return SizedBox(height: 22, child: password.isEmpty ? null : Semantics(
        liveRegion: true, label: context.tr(valid ? 'Password meets all requirements' : 'Password requirements'),
        child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart,
          child: Row(key: const ValueKey('auth-password-hint'), children: [
            for (final (met,label) in rules) ...[
              Icon(met ? Icons.check_circle : Icons.radio_button_unchecked, size: 14,
                color: met ? scheme.secondary : scheme.onSurfaceVariant),
              const SizedBox(width: 3),
              EngiText(label, style: TextStyle(fontSize: 11.5,
                color: met ? scheme.secondary : scheme.onSurfaceVariant)),
              const SizedBox(width: 8),
            ],
          ])),
      ));
    },
  );

  Widget _policyLinks() => Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final policy in ['Terms of Use','Privacy Policy'])
        TextButton(onPressed: () => showAuthPolicy(context, privacy: policy == 'Privacy Policy'),
          style: TextButton.styleFrom(visualDensity: VisualDensity.compact,
            minimumSize: const Size(0, 24), padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap),
          child: EngiText(policy, style: const TextStyle(fontSize: 11.5))),
    ]);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final cardColor = scheme.brightness == Brightness.light
        ? Color.lerp(scheme.surface, Colors.white, .67)!
        : scheme.surface;
    final switchDisabled = _isLoading || _switching;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final viewportSize = MediaQuery.sizeOf(context);
    final pairedIdentity = viewportSize.width >= 640;
    final spaciousLogin = !_isSignUp && viewportSize.height >= 680;

    final fields = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
                        EngiAuthHeader(isSignUp: _isSignUp, showBrand: false),
                        Padding(
                          padding: EdgeInsets.only(top: _isSignUp ? 8 : spaciousLogin ? 26 : 16, bottom: _isSignUp ? 8 : spaciousLogin ? 22 : 12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                        if (_isSignUp) ...[
                           Builder(builder: (context) {
                             final displayName = _labeledField('Display name', TextFormField(
                            key: const ValueKey('auth-name'),
                            textAlign: TextAlign.start,
                            controller: _nameController,
                            onChanged: _fieldChanged,
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.next,
                            autofillHints: const [AutofillHints.name],
                            decoration: _field('Display name', Icons.person_outline),
                          ));
                             final username = _labeledField('Username', TextFormField(
                            key: const ValueKey('auth-username'),
                            controller: _usernameController,
                            textDirection: TextDirection.ltr,
                            onChanged: _usernameChanged,
                            textInputAction: TextInputAction.next,
                            autocorrect: false, enableSuggestions: false,
                            decoration: _field('Username', Icons.alternate_email).copyWith(
                              hintText: context.tr(pairedIdentity ? 'Optional' : 'Optional · generated if empty')),
                          ), showUsernameStatus: !pairedIdentity);
                             if (!pairedIdentity) return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                               children: [displayName, const SizedBox(height: 8), username]);
                             return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                               Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                 Expanded(child: displayName), const SizedBox(width: 12),
                                 Expanded(child: username),
                               ]),
                               SizedBox(height: 16, child: Align(
                                 alignment: AlignmentDirectional.centerEnd,
                                 child: EngiText(_usernameStatus ?? 'Generated automatically if empty', maxLines: 1,
                                   style: TextStyle(fontSize: 11.5, color: _usernameStatus == null ? scheme.onSurfaceVariant : _usernameTaken ? scheme.error : scheme.secondary)),
                               )),
                             ]);
                           }),
                           SizedBox(height: pairedIdentity ? 2 : 8),
                         ],
                        _labeledField(_isSignUp ? 'Email address' : 'Email or username', TextFormField(
                          key: const ValueKey('auth-email'),
                          textDirection: TextDirection.ltr,
                          textAlign: TextAlign.left,
                          controller: _emailController,
                            onChanged: _fieldChanged,
                          keyboardType: _isSignUp ? TextInputType.emailAddress : TextInputType.text,
                          textInputAction: TextInputAction.next,
                          autofillHints: _isSignUp ? const [AutofillHints.email] : const [AutofillHints.username],
                          decoration: _field(_isSignUp ? 'Email address' : 'Email or username', Icons.email_outlined),
                        )),
                        SizedBox(height: _isSignUp ? 8 : spaciousLogin ? 26 : 16),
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
                        )),
                        if (!_isSignUp) ...[
                          const SizedBox(height: 5),
                          Row(children: [
                            Checkbox(value: _rememberMe, onChanged: switchDisabled ? null : (value) => setState(() => _rememberMe = value ?? false),
                              visualDensity: VisualDensity.compact, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
                            Expanded(child: GestureDetector(onTap: switchDisabled ? null : () => setState(() => _rememberMe = !_rememberMe),
                              child: const EngiText('Remember me', style: TextStyle(fontSize: 13)))),
                            const SizedBox(width: 8),
                            TextButton(
                              key: const ValueKey('auth-forgot-password'),
                              onPressed: switchDisabled ? null : _forgotPassword,
                              style: TextButton.styleFrom(
                                foregroundColor: scheme.secondary,
                                textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                 padding: EdgeInsets.zero,
                                 minimumSize: const Size(0, 34),
                                 tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const EngiText('Forgot password?'),
                            ),
                          ]),
                        ],
                        if (_isSignUp) ...[
                          const SizedBox(height: 8),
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
                          )),
                          const SizedBox(height: 4),
                          _requirements(scheme),
                          Row(children: [
                            Checkbox(value: _acceptedPolicies, onChanged: switchDisabled ? null : (value) => setState(() => _acceptedPolicies = value ?? false),
                              visualDensity: VisualDensity.compact, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap),
                            Expanded(child: GestureDetector(onTap: switchDisabled ? null : () => setState(() => _acceptedPolicies = !_acceptedPolicies),
                              child: const EngiText('I agree to the terms and privacy policy.', style: TextStyle(fontSize: 13)))),
                          ]),
                        ],
                        if (_message != null) ...[
                          const SizedBox(height: 12),
                          Semantics(liveRegion: true, child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: (_messageIsError ? scheme.error : scheme.secondary).withValues(alpha: .08),
                              borderRadius: BorderRadius.circular(10)),
                            child: EngiText(_message!, style: TextStyle(
                              color: _messageIsError ? scheme.error : scheme.secondary)))),
                        ],
                            ],
                          ),
                        ),

      ],
    );
    final submitAction = Column(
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
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            backgroundColor: EngiColors.accent,
                            foregroundColor: EngiColors.accentInk,
                            minimumSize: const Size(0, 48),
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
                                  EngiText(_isSignUp ? 'Create account' : 'Sign in'),
                                  const SizedBox(width: 10), const Icon(Icons.arrow_forward, size: 18),
                                ]),
                        )),
                          ],
                        );
    final footer = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
                        Divider(height: 16, color: scheme.outlineVariant.withValues(alpha: .65)),
                        TextButton(
                          onHover: (hovered) => setState(() => _switchHovered = hovered),
                          onPressed: switchDisabled ? null : _switchMode,
                           style: TextButton.styleFrom(minimumSize: const Size(0, 30),
                             padding: const EdgeInsets.symmetric(vertical: 4), tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                          child: Text.rich(
                            TextSpan(
                              text: '${context.tr(_isSignUp ? 'Already have an account?' : 'New to EngiBridge?')} ',
                              style: TextStyle(
                                color: switchDisabled
                                    ? scheme.onSurface.withValues(alpha: .38)
                                    : scheme.onSurfaceVariant,
                              ),
                              children: [
                                TextSpan(
                                  text: context.tr(_isSignUp ? 'Sign in' : 'Create an account'),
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
                        const SizedBox(height: 2),
                        _policyLinks(),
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
              final inset = compact ? 12.0 : 16.0;
              final verticalPadding = compact ? 16.0 : 18.0;
              final horizontalPadding = viewport.maxWidth < 420 ? 20.0 : 30.0;
              final cardHeight = (viewport.maxHeight - inset * 2).clamp(0.0, 720.0).toDouble();

              return Padding(
                padding: EdgeInsets.all(inset),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 510),
                    child: SizedBox(
                      width: double.infinity,
                      height: cardHeight,
                      child: _appear(context, AbsorbPointer(
                        absorbing: switchDisabled,
                        child: ExcludeFocus(
                          excluding: switchDisabled,
                          child: _flipCard(DecoratedBox(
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
                                    child: Padding(
                                      padding: EdgeInsets.symmetric(horizontal: horizontalPadding, vertical: verticalPadding),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.stretch,
                                        children: [
                                          Stack(children: [
                                            const Center(child: EngiAuthBrand(key: ValueKey('auth-stationary-brand'), compact: true)),
                                            PositionedDirectional(top: 0, end: 0, child: PopupMenuButton<String>(
                                              tooltip: context.tr('Preferences'),
                                              icon: const Icon(Icons.settings_outlined, size: 20),
                                              onSelected: (value) {
                                                if (value == 'en' || value == 'ar') {
                                                  appPreferences.setLanguage(value);
                                                } else {
                                                  appPreferences.setThemeMode(ThemeMode.values.byName(value));
                                                }
                                              },
                                              itemBuilder: (_) => [
                                                CheckedPopupMenuItem(value: 'en', checked: appPreferences.locale.languageCode == 'en', child: const EngiText('English')),
                                                CheckedPopupMenuItem(value: 'ar', checked: appPreferences.locale.languageCode == 'ar', child: const Text('العربية')),
                                                const PopupMenuDivider(),
                                                for (final mode in ThemeMode.values)
                                                  CheckedPopupMenuItem(value: mode.name, checked: appPreferences.themeMode == mode,
                                                    child: EngiText(switch (mode) { ThemeMode.light => 'Light', ThemeMode.dark => 'Dark', ThemeMode.system => 'System' })),
                                              ],
                                            )),
                                          ]),
                                          Expanded(
                                            child: ClipRect(
                                              child: LayoutBuilder(
                                                  builder: (context, available) => FittedBox(
                                                    key: const ValueKey('auth-content-fit'),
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
                                                          children: [
                                                            Column(mainAxisSize: MainAxisSize.min,
                                                              crossAxisAlignment: CrossAxisAlignment.stretch,
                                                              children: [fields, submitAction]),
                                                            const SizedBox(height: 10),
                                                            footer,
                                                          ],
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          )),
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
