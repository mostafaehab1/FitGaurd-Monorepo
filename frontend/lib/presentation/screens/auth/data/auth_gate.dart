import 'package:fit_guard_app/presentation/navigation/curved_bottom_nav.dart';
import 'package:fit_guard_app/features/admin/admin_dashboard_screen.dart';
import 'package:fit_guard_app/presentation/screens/auth/data/auth_repo.dart';
import 'package:fit_guard_app/presentation/screens/auth/data/user_model.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/login_screen.dart';
import 'package:fit_guard_app/presentation/screens/onboarding/user_info_screen.dart';
import 'package:flutter/material.dart';
import 'package:fit_guard_app/shared/loading_states.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key});
  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late Future<UserModel?> _future = AuthRepo().autoLogin();

  void _retry() => setState(() {
    _future = AuthRepo().autoLogin();
  });

  Future<void> _signOut() async {
    await AuthRepo().logout();
    if (mounted) {
      setState(() {
        _future = Future.value(null);
      });
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<UserModel?>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return Scaffold(
          body: OfflineAwareLoading(
            onRetry: () async => _retry(),
            skeleton: const DashboardSkeleton(),
          ),
        );
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: Stack(
            children: [
              DataErrorState(
                error: snapshot.error,
                onRetry: () async => _retry(),
                title: 'Couldn’t load your account',
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 24,
                child: Center(
                  child: TextButton(
                    onPressed: _signOut,
                    child: const Text('Sign out'),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      final user = snapshot.data;
      if (user == null) return const LoginScreenDark();
      if (user.role == 'admin') return const AdminDashboardScreen();
      if (!user.onboardingCompleted) return const UserInfoScreen();
      return const CurvedBottomNav();
    },
  );
}
