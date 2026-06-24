import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class PrefHelper {
  static const _accessKey = 'auth_token';
  static const _refreshKey = 'refresh_token';
  static const _nameKey = 'user_name';
  static const _emailKey = 'user_email';
  static const _roleKey = 'user_role';
  static const _imageKey = 'user_image';
  static const _profileKey = 'user_info';
  static const _onboardingKey = 'onboarding_completed';

  static Future<void> saveSession({
    required String accessToken,
    required String refreshToken,
    required String name,
    required String email,
    required String role,
    required bool onboardingCompleted,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessKey, accessToken);
    await prefs.setString(_refreshKey, refreshToken);
    await prefs.setString(_nameKey, name);
    await prefs.setString(_emailKey, email);
    await prefs.setString(_roleKey, role);
    await prefs.setBool(_onboardingKey, onboardingCompleted);
  }

  static Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_accessKey, accessToken);
    await prefs.setString(_refreshKey, refreshToken);
  }

  static Future<void> updateIdentity({String? name, String? email}) async {
    final prefs = await SharedPreferences.getInstance();
    if (name != null && name.trim().isNotEmpty) {
      await prefs.setString(_nameKey, name.trim());
    }
    if (email != null && email.trim().isNotEmpty) {
      await prefs.setString(_emailKey, email.trim());
    }
  }

  static Future<void> saveUserInfo(Map<String, dynamic> profile) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_profileKey, jsonEncode(profile));
  }

  static Future<Map<String, dynamic>?> getUserInfo() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_profileKey);
    if (raw == null) return null;
    try {
      return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return null;
    }
  }

  static Future<String?> getToken() async =>
      (await SharedPreferences.getInstance()).getString(_accessKey);
  static Future<String?> getRefreshToken() async =>
      (await SharedPreferences.getInstance()).getString(_refreshKey);
  static Future<String> getUserName() async =>
      (await SharedPreferences.getInstance()).getString(_nameKey) ?? 'Guest';
  static Future<String> getUserEmail() async =>
      (await SharedPreferences.getInstance()).getString(_emailKey) ?? '';
  static Future<String> getUserRole() async =>
      (await SharedPreferences.getInstance()).getString(_roleKey) ?? 'user';
  static Future<String?> getUserImage() async =>
      (await SharedPreferences.getInstance()).getString(_imageKey);
  static Future<bool> hasCompletedOnboarding() async =>
      (await SharedPreferences.getInstance()).getBool(_onboardingKey) ?? false;
  static Future<void> setOnboardingCompleted(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(_onboardingKey, value);

  static Future<void> continueAsGuest() async {
    await clearAll();
    await updateIdentity(name: 'Guest');
  }

  static Future<void> clearAll() async =>
      (await SharedPreferences.getInstance()).clear();
  static Future<void> clearUser() => clearAll();
}
