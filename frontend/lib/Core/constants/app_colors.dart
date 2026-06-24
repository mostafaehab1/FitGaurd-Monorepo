import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const primary = Color(0xFF16A34A);
  static const primaryDark = Color(0xFF15803D);
  static const primarySoft = Color(0xFFDCFCE7);
  static const secondary = Color(0xFFF97316);
  static const secondarySoft = Color(0xFFFFEDD5);

  static const background = Color(0xFFF7F8FA);
  static const surface = Color(0xFFFFFFFF);
  static const cardBackground = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFF1F5F9);

  static const textPrimary = Color(0xFF111827);
  static const textSecondary = Color(0xFF6B7280);
  static const textTertiary = Color(0xFF9CA3AF);

  static const success = Color(0xFF22C55E);
  static const warning = Color(0xFFF59E0B);
  static const error = Color(0xFFEF4444);
  static const info = Color(0xFF2563EB);

  static const protein = Color(0xFF2563EB);
  static const carbs = Color(0xFFF97316);
  static const fats = Color(0xFFF59E0B);
  static const calories = Color(0xFFEF4444);
  static const steps = Color(0xFF16A34A);
  static const active = Color(0xFF2563EB);

  static const border = Color(0xFFE5E7EB);
  static const borderLight = Color(0xFFF1F5F9);

  static const tagIntense = error;
  static const tagIntermediate = warning;
  static const tagBeginner = success;
  static const matchHigh = success;
  static const matchMedium = warning;
  static const matchLow = error;

  static const primaryGradient = LinearGradient(
    colors: [Color(0xFF15803D), Color(0xFF22C55E)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const cardGradient = LinearGradient(
    colors: [Color(0xFFFFFFFF), Color(0xFFF7F8FA)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const splashGradient = LinearGradient(
    colors: [Color(0xFF15803D), Color(0xFF16A34A)],
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
  );

  static Color overlay = Colors.black.withValues(alpha: 0.42);
  static Color cardOverlay = Colors.black.withValues(alpha: 0.06);
}
