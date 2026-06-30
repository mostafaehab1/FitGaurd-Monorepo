// ignore_for_file: file_names

import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/presentation/screens/auth/data/auth_repo.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/material.dart';

class SignupScreenDark extends StatefulWidget {
  const SignupScreenDark({super.key});

  @override
  State<SignupScreenDark> createState() => _SignupScreenDarkState();
}

class _SignupScreenDarkState extends State<SignupScreenDark> {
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

  Future<void> _register() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _offlineError = false;
    });
    try {
      await AuthRepo().register(_email.text.trim(), _password.text);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(
            Icons.mark_email_read_outlined,
            color: AppColors.primary,
            size: 38,
          ),
          title: const Text('Verify your email'),
          content: const Text(
            'We sent a verification link to your inbox. Verify your email, then return to sign in.',
            textAlign: TextAlign.center,
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Back to sign in'),
            ),
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (isOfflineError(error)) {
        if (mounted) setState(() => _offlineError = true);
        return;
      }
      _snack(
        error is ApiError && error.statusCode == 409
            ? 'An account with this email already exists.'
            : error is ApiError && error.statusCode == 422
            ? 'Check your email and password, then try again.'
            : 'Account creation is temporarily unavailable.',
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  @override
  Widget build(BuildContext context) => AuthLayout(
    title: 'Create your account',
    subtitle: 'Start with secure access, then build your fitness profile.',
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
            hint: 'Use 8 or more characters',
            icon: Icons.lock_outline_rounded,
            obscure: _obscure,
            textInputAction: TextInputAction.done,
            onSubmitted: _loading ? null : _register,
            suffix: IconButton(
              tooltip: _obscure ? 'Show password' : 'Hide password',
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(
                _obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
              ),
            ),
            validator: (value) =>
                (value?.length ?? 0) < 8 ? 'Use at least 8 characters' : null,
          ),
          if (_offlineError) ...[
            const SizedBox(height: 14),
            const InlineOfflineError(),
          ],
          const SizedBox(height: 12),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.verified_user_outlined,
                color: AppColors.primary,
                size: 18,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Your fitness details are collected securely after email verification.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          AppButton(
            label: 'Create account',
            icon: Icons.person_add_alt_1_rounded,
            loading: _loading,
            onPressed: _register,
          ),
          const SizedBox(height: 16),
          // Wrap (not Row) so the prompt text is never truncated — on a
          // narrow screen the button flows to a second centered line instead.
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Already have an account?',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: _loading ? null : () => Navigator.pop(context),
                child: const Text('Sign in'),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
