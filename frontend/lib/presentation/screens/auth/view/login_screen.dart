import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/features/admin/admin_dashboard_screen.dart';
import 'package:fit_guard_app/presentation/navigation/curved_bottom_nav.dart';
import 'package:fit_guard_app/presentation/screens/auth/data/auth_repo.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/Signup.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/forgot_password_screen.dart';
import 'package:fit_guard_app/presentation/screens/onboarding/user_info_screen.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/material.dart';

class LoginScreenDark extends StatefulWidget {
  const LoginScreenDark({super.key});

  @override
  State<LoginScreenDark> createState() => _LoginScreenDarkState();
}

class _LoginScreenDarkState extends State<LoginScreenDark> {
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _loading = false;
  bool _obscure = true;
  bool _offlineError = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _offlineError = false;
    });
    try {
      final user = await AuthRepo().login(_email.text.trim(), _password.text);
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => user.role == 'admin'
              ? const AdminDashboardScreen()
              : user.onboardingCompleted
              ? const CurvedBottomNav()
              : const UserInfoScreen(),
        ),
        (_) => false,
      );
    } catch (error) {
      if (isOfflineError(error)) {
        if (mounted) setState(() => _offlineError = true);
        return;
      }
      final message = error is ApiError && error.code == 'EMAIL_NOT_VERIFIED'
          ? 'Please verify your email before signing in.'
          : error is ApiError && error.statusCode == 401
          ? 'Email or password is incorrect.'
          : error is ApiError && error.statusCode == 403
          ? 'This account is currently unavailable.'
          : 'Sign in is temporarily unavailable. Please try again.';
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message), backgroundColor: AppColors.error),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
    title: 'Welcome back',
    subtitle: 'Sign in to continue your training journey.',
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            controller: _email,
            label: 'Email address',
            hint: 'you@example.com',
            icon: Icons.mail_outline_rounded,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            validator: (value) => value == null || !value.contains('@')
                ? 'Enter a valid email address'
                : null,
          ),
          const SizedBox(height: 16),
          AppTextField(
            controller: _password,
            label: 'Password',
            hint: 'At least 8 characters',
            icon: Icons.lock_outline_rounded,
            obscure: _obscure,
            textInputAction: TextInputAction.done,
            onSubmitted: _loading ? null : _login,
            suffix: IconButton(
              tooltip: _obscure ? 'Show password' : 'Hide password',
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
            validator: (value) => (value?.length ?? 0) < 8
                ? 'Password must contain at least 8 characters'
                : null,
          ),
          if (_offlineError) ...[
            const SizedBox(height: 14),
            const InlineOfflineError(),
          ],
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: _loading
                  ? null
                  : () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ForgotPasswordScreen(
                          initialEmail: _email.text.trim(),
                        ),
                      ),
                    ),
              child: const Text('Forgot password?'),
            ),
          ),
          const SizedBox(height: 8),
          AppButton(
            label: 'Sign in',
            icon: Icons.login_rounded,
            loading: _loading,
            onPressed: _login,
          ),
          const SizedBox(height: 16),
          // Wrap (not Row) so the prompt text is never truncated — on a
          // narrow screen the button flows to a second centered line instead.
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'New to FitGuard?',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _loading
                    ? null
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const SignupScreenDark(),
                        ),
                      ),
                child: const Text('Create account'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
