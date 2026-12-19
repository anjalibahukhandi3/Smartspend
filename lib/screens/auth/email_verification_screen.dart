import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/motion/app_logo.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/widgets/premium_motion.dart';
import '../../models/user_profile.dart';
import '../../providers/auth_provider.dart';
import '../../providers/user_provider.dart';
import '../onboarding/onboarding_screen.dart';
import 'login_screen.dart';
import 'shared_auth_components.dart';

enum EmailVerificationPurpose { signup, recovery }

class EmailVerificationScreen extends StatefulWidget {
  const EmailVerificationScreen({
    super.key,
    required this.email,
    required this.purpose,
    this.fullName = '',
  });

  final String email;
  final EmailVerificationPurpose purpose;
  final String fullName;

  @override
  State<EmailVerificationScreen> createState() =>
      _EmailVerificationScreenState();
}

class _EmailVerificationScreenState extends State<EmailVerificationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _loading = false;
  bool _resending = false;

  bool get _isSignup => widget.purpose == EmailVerificationPurpose.signup;

  @override
  void dispose() {
    _codeCtrl.dispose();
    _passwordCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    final auth = context.read<AuthProvider>();
    final error = _isSignup
        ? await auth.verifySignupEmail(widget.email, _codeCtrl.text)
        : await auth.completePasswordRecovery(
            email: widget.email,
            token: _codeCtrl.text,
            newPassword: _passwordCtrl.text,
          );
    if (!mounted) return;
    setState(() => _loading = false);
    if (error != null) {
      _showMessage(error);
      return;
    }

    if (_isSignup) {
      context.read<UserProvider>().updateUser(
        UserProfile(fullName: widget.fullName, email: widget.email),
      );
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const OnboardingScreen(setupAfter: true),
        ),
        (_) => false,
      );
    } else {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => LoginScreen(
            initialError: 'Password updated. Sign in with your new password.',
            initialEmail: widget.email,
          ),
        ),
        (_) => false,
      );
    }
  }

  Future<void> _resend() async {
    setState(() => _resending = true);
    final auth = context.read<AuthProvider>();
    final error = _isSignup
        ? await auth.resendSignupEmail(widget.email)
        : await auth.sendPasswordRecoveryCode(widget.email);
    if (!mounted) return;
    setState(() => _resending = false);
    if (error == null) {
      _codeCtrl.clear();
      _showMessage(
        'A new code was sent to ${widget.email}. Use the complete newest code; older codes no longer work.',
      );
      return;
    }
    _showMessage(error);
  }

  void _skipForNow() {
    context.read<UserProvider>().updateUser(
      UserProfile(fullName: widget.fullName, email: widget.email),
    );
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => const OnboardingScreen(setupAfter: true),
      ),
      (_) => false,
    );
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final title = _isSignup ? 'Verify your email' : 'Reset your password';
    return AuthScreenScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(
            child: AppLogo(size: 72, variant: AppLogoVariant.markOnly),
          ),
          const SizedBox(height: AuthSpacing.md),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyles.h1(context)
                .copyWith(color: AppColors.darkTextPrimary, fontSize: 26),
          ),
          const SizedBox(height: AuthSpacing.xs),
          Text(
            _isSignup
                ? 'Enter the complete newest code sent to ${widget.email}. Resending replaces earlier codes.'
                : 'Enter the code sent to ${widget.email}, then choose a new password.',
            textAlign: TextAlign.center,
            style: TextStyles.body(context, color: AppColors.darkTextSecondary),
          ),
          const SizedBox(height: AuthSpacing.lg),
          AuthGlassContainer(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _codeCtrl,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    textInputAction: _isSignup
                        ? TextInputAction.done
                        : TextInputAction.next,
                    // Supabase projects can configure email OTP length, so
                    // don't silently truncate a code longer than six digits.
                    maxLength: 12,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    textAlign: TextAlign.center,
                    style: TextStyles.h2(context).copyWith(
                      color: Colors.white,
                      letterSpacing: 8,
                    ),
                    cursorColor: Colors.white,
                    decoration: const InputDecoration(
                      labelText: 'Email code',
                      hintText: '000000',
                      counterText: '',
                      labelStyle: TextStyle(color: Colors.white70),
                      hintStyle: TextStyle(color: Colors.white38),
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter the full code from your email'
                        : null,
                  ),
                  if (!_isSignup) ...[
                    const SizedBox(height: AuthSpacing.md),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: true,
                      textInputAction: TextInputAction.next,
                      style: const TextStyle(color: Colors.white),
                      cursorColor: Colors.white,
                      decoration: const InputDecoration(
                        labelText: 'New password',
                        labelStyle: TextStyle(color: Colors.white70),
                      ),
                      validator: (value) => value == null || value.length < 8
                          ? 'Password must be at least 8 characters'
                          : null,
                    ),
                    const SizedBox(height: AuthSpacing.md),
                    TextFormField(
                      controller: _confirmCtrl,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      style: const TextStyle(color: Colors.white),
                      cursorColor: Colors.white,
                      decoration: const InputDecoration(
                        labelText: 'Confirm new password',
                        labelStyle: TextStyle(color: Colors.white70),
                      ),
                      validator: (value) => value != _passwordCtrl.text
                          ? 'Passwords do not match'
                          : null,
                    ),
                  ],
                  const SizedBox(height: AuthSpacing.lg),
                  MorphingLoadingButton(
                    label: _isSignup ? 'Verify email' : 'Update password',
                    loading: _loading,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: AuthSpacing.sm),
                  TextButton(
                    onPressed: _resending ? null : _resend,
                    child: Text(_resending ? 'Sending code…' : 'Resend code'),
                  ),
                ],
              ),
            ),
          ),
          if (_isSignup) ...[
            const SizedBox(height: AuthSpacing.md),
            TextButton(
              onPressed: _skipForNow,
              child: const Text('Skip for now'),
            ),
            Text(
              'You can verify later, but this account cannot sign in until its email is verified.',
              textAlign: TextAlign.center,
              style: TextStyles.caption(context)
                  .copyWith(color: AppColors.darkTextSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
