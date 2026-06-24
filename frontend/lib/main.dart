import 'package:fit_guard_app/Core/connectivity/connectivity_controller.dart';
import 'package:fit_guard_app/Core/network/dio_client.dart';
import 'package:fit_guard_app/Core/routes/app_routes.dart';
import 'package:fit_guard_app/Core/theme/app_theme.dart';
import 'package:fit_guard_app/presentation/animated_splash_screen.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/material.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await ConnectivityController.instance.initialize();
  DioClient.onSessionExpired = () {
    AppRoutes.navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/login',
      (_) => false,
    );
  };
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    navigatorKey: AppRoutes.navigatorKey,
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light,
    routes: AppRoutes.routes,
    home: const AnimatedSplashScreenWidget(),
    builder: (context, child) =>
        ConnectivityBannerHost(child: child ?? const SizedBox.shrink()),
  );
}
