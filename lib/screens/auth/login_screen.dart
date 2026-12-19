import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_strings.dart';
import '../../core/motion/app_logo.dart';
import '../../core/services/cloud_settings.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/text_styles.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/premium_motion.dart';
import '../../providers/auth_provider.dart';
import '../dashboard/main_shell.dart';
import '../onboarding/onboarding_screen.dart';
import '../onboarding/setup_screen.dart';
import 'register_screen.dart';
import 'forgot_password_screen.dart';
import 'shared_auth_components.dart';
import 'email_verification_screen.dart';

class LoginScreen extends StatefulWidget {
  final String? initialError;
  final String? initialEmail;
  const LoginScreen({super.key, this.initialError, this.initialEmail});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  // No pre-filled demo credentials — the tester logs in with their own
  // values (the app is a UI demo; no real auth happens here).
  final _emailCtrl = TextEditingController();
  final _pwdCtrl = TextEditingController();
  bool _loading = false;
  String? _emailAuthError;
  String? _passwordAuthError;
  bool _rememberMe = true;
  // Google sign-in state. On web the page redirects away to the Google
  // account chooser; on Android/iOS the browser returns through the
  // io.supabase.spendsmart://login-callback deep link and the provider
  // publishes the session — [_onAuthChanged] then completes the hand-off
  // exactly like a normal login.
  bool _loadingGoogle = false;
  bool _awaitingOAuth = false;
  bool _handedOff = false;
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  late final AuthProvider _auth;

  @override
  void initState() {
    super.initState();
    _entrance.forward();
    _emailCtrl.text = widget.initialEmail ?? '';
    _emailCtrl.addListener(() {
      if (_emailAuthError == null) return;
      setState(() => _emailAuthError = null);
      _formKey.currentState?.validate();
    });
    _pwdCtrl.addListener(() {
      if (_passwordAuthError == null) return;
      setState(() => _passwordAuthError = null);
      _formKey.currentState?.validate();
    });
    _auth = context.read<AuthProvider>()..addListener(_onAuthChanged);
    final initialError = widget.initialError;
    if (initialError != null && initialError.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(
            SnackBar(
              content: Text(initialError),
              behavior: SnackBarBehavior.floating,
              duration: const Duration(seconds: 6),
              action: initialError.toLowerCase().contains('confirm your email')
                  ? SnackBarAction(
                      label: 'Verify',
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => EmailVerificationScreen(
                            email: _emailCtrl.text.trim(),
                            purpose: EmailVerificationPurpose.signup,
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
          );
      });
    }
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    _emailCtrl.dispose();
    _pwdCtrl.dispose();
    _entrance.dispose();
    super.dispose();
  }

  /// Completes the OAuth return: when the browser hands the session
  /// back, AuthProvider publishes the signed-in state and we take the
  /// same hand-off path as [_login]. Guarded by [_awaitingOAuth] so the
  /// listener never races the email/password flow below.
  Future<void> _onAuthChanged() async {
    if (!_awaitingOAuth || _handedOff || !mounted) return;
    final auth = context.read<AuthProvider>();
    if (!auth.isLoggedIn) return;
    _awaitingOAuth = false;
    _handedOff = true;
    final destination = await _destinationAfterLogin(auth);
    if (!mounted) return;
    await showPremiumSuccess(context);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => destination),
      (_) => false,
    );
  }

  Future<Widget> _destinationAfterLogin(AuthProvider auth) async {
    await CloudSettings.instance.ensureLoaded();
    final setupDone = auth.isCloudAccount
        ? CloudSettings.instance.getBool(SettingKeys.setupDone) ?? false
        : auth.isSetupDone;
    if (setupDone) return const MainShell();
    return await auth.hasSeenTutorial()
        ? const SetupScreen()
        : const OnboardingScreen(setupAfter: true);
  }

  Future<void> _signInWithGoogle() async {
    if (_loadingGoogle || _handedOff) return;
    setState(() {
      _loadingGoogle = true;
      _awaitingOAuth = true;
    });
    final error = await context.read<AuthProvider>().signInWithGoogle();
    if (!mounted) return;
    if (error != null) {
      setState(() {
        _loadingGoogle = false;
        _awaitingOAuth = false;
      });
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(content: Text(error), behavior: SnackBarBehavior.floating),
        );
      return;
    }
    setState(() => _loadingGoogle = false);
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    // Real local authentication — accounts come from the AuthProvider
    // store (created on the Register screen). A returned error is shown
    // as a snackbar and the form stays open for retry.
    final auth = context.read<AuthProvider>();
    final error = await auth.login(
      email: _emailCtrl.text.trim(),
      password: _pwdCtrl.text,
    );
    if (!mounted) return;
    if (error != null) {
      setState(() => _loading = false);
      final normalized = error.toLowerCase();
      if (normalized.contains('no account found') ||
          normalized.contains('user not found')) {
        setState(() => _emailAuthError = 'No account found for this email');
        _formKey.currentState?.validate();
        return;
      }
      if (normalized == 'incorrect password') {
        setState(() => _passwordAuthError = 'Password is incorrect');
        _formKey.currentState?.validate();
        return;
      }
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(error),
            behavior: SnackBarBehavior.floating,
            action: error.toLowerCase().contains('confirm your email')
                ? SnackBarAction(
                    label: 'Verify',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => EmailVerificationScreen(
                          email: _emailCtrl.text.trim(),
                          purpose: EmailVerificationPurpose.signup,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
        );
      return;
    }
    // Restore the account name saved at registration (never invented
    // here) so the dashboard greets the right person. The two original
    // comment lines below are kept from the earlier flow; when the
    // account already has a stored name, that name is used instead of
    // an empty one.
    final destination = await _destinationAfterLogin(auth);
    if (!mounted) return;
    await showPremiumSuccess(context);
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => destination),
      (_) => false,
    );
  }

  void _demoSnack(String label) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('$label — ${AppStrings.demoOnly}')));
  }

  @override
  Widget build(BuildContext context) {
    return AuthScreenScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ═══ Logo + heading ═══
          AuthStaggerItem(
            controller: _entrance,
            start: 0.0,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const AppLogo(size: 88, variant: AppLogoVariant.markOnly),
                const SizedBox(height: AuthSpacing.sm),
                Text(
                  'Welcome Back',
                  textAlign: TextAlign.center,
                  style: TextStyles.h1(context).copyWith(
                    color: AppColors.darkTextPrimary,
                    fontSize: 28,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Log in to keep tracking your spending.',
                  style: TextStyles.body(
                    context,
                    color: AppColors.darkTextSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
          const SizedBox(height: AuthSpacing.lg),

          // ═══ Form (solid surface card) ═══
          AuthStaggerItem(
            controller: _entrance,
            start: 0.12,
            child: AuthGlassContainer(
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Email
                    AuthTextField(
                      controller: _emailCtrl,
                      validator: (value) =>
                          _emailAuthError ?? Validators.email(value),
                      keyboardType: TextInputType.emailAddress,
                      label: 'Email',
                      hint: 'you@example.com',
                      prefixIcon: Icons.alternate_email_rounded,
                      autofillHints: const [AutofillHints.email],
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: AuthSpacing.md),
                    // Password — now uses the SAME permanent-label design
                    // as AuthTextField, so no clipping, no floating-label
                    // collision with prefix icon.
                    AuthPasswordField(
                      controller: _pwdCtrl,
                      label: 'Password',
                      validator: (value) =>
                          _passwordAuthError ?? Validators.required(value),
                      textInputAction: TextInputAction.done,
                    ),
                    const SizedBox(height: AuthSpacing.sm),
                    // Remember me + Forgot password — Flexible on both sides
                    // so the row never overflows on small screens.
                    AuthRememberMeRow(
                      remember: _rememberMe,
                      onRememberChanged: (v) => setState(() => _rememberMe = v),
                      onForgotPassword: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const ForgotPasswordScreen(),
                        ),
                      ),
                    ),
                    const SizedBox(height: AuthSpacing.lg),
                    // Log In button
                    MorphingLoadingButton(
                      label: 'Log In',
                      loading: _loading,
                      onPressed: _login,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: AuthSpacing.lg),

          // ═══ Social: divider + full-width outlined buttons ═══
          AuthStaggerItem(
            controller: _entrance,
            start: 0.24,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const AuthDividerRow(),
                const SizedBox(height: AuthSpacing.md),
                AuthSocialButtonWide(
                  label: 'Continue with Google',
                  customIcon: const GoogleGIcon(size: 22),
                  loading: _loadingGoogle,
                  onTap: _signInWithGoogle,
                ),
                const SizedBox(height: AuthSpacing.sm),
                AuthSocialButtonWide(
                  label: 'Continue with Apple · Coming soon',
                  icon: Icons.apple_rounded,
                  iconColor: AppColors.darkTextPrimary,
                  onTap: () => _demoSnack('Apple sign-in is coming soon'),
                ),
              ],
            ),
          ),
          const SizedBox(height: AuthSpacing.lg),

          // ═══ Sign up link (centered text — matches register's pattern) ═══
          AuthStaggerItem(
            controller: _entrance,
            start: 0.32,
            child: Center(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const RegisterScreen()),
                  );
                },
                child: RichText(
                  textAlign: TextAlign.center,
                  text: const TextSpan(
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 14,
                      color: AppColors.darkTextSecondary,
                    ),
                    children: [
                      TextSpan(text: 'New here? '),
                      TextSpan(
                        text: 'Create account',
                        style: TextStyle(
                          color: AppColors.primaryIndigo,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: AuthSpacing.lg),
        ],
      ),
    );
  }
}
