import 'package:fit_guard_app/presentation/animated_splash_screen.dart';
import 'package:fit_guard_app/presentation/navigation/curved_bottom_nav.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/login_screen.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/forgot_password_screen.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/reset_password_screen.dart';
import 'package:fit_guard_app/features/coaches/coach_application_screen.dart';
import 'package:fit_guard_app/features/coaches/coaches_screen.dart';
import 'package:fit_guard_app/features/admin/admin_dashboard_screen.dart';
import 'package:fit_guard_app/features/coach_workspace/coach_workspace_screen.dart';
import 'package:fit_guard_app/features/notifications/notifications_screen.dart';
import 'package:fit_guard_app/features/progress/screens/history_screen.dart';
import 'package:fit_guard_app/features/progress/screens/progress_dashboard_screen.dart';
import 'package:flutter/material.dart';

class AppRoutes {
  static final navigatorKey = GlobalKey<NavigatorState>();
  static final Map<String, WidgetBuilder> routes = {
    '/splash': (_) => const AnimatedSplashScreenWidget(),
    '/login': (_) => const LoginScreenDark(),
    '/forgot-password': (_) => const ForgotPasswordScreen(),
    '/reset-password': (_) => const ResetPasswordScreen(),
    '/main': (_) => const CurvedBottomNav(),
    '/coaches': (_) => const CoachesScreen(),
    '/coach-application': (_) => const CoachApplicationScreen(),
    '/coach-workspace': (_) => const CoachWorkspaceScreen(),
    '/admin': (_) => const AdminDashboardScreen(),
    '/notifications': (_) => const NotificationsScreen(),
    '/progress': (_) => const ProgressDashboardScreen(),
    '/history': (_) => const HistoryScreen(),
  };
}
