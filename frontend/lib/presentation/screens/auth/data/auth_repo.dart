import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/network/api_service.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/presentation/screens/auth/data/user_model.dart';

class AuthRepo {
  final ApiService _api = ApiService();

  Future<void> register(String email, String password) async {
    final value = await _api.post(ApiEndpoints.register, {
      'email': email,
      'password': password,
    });
    if (value is ApiError) throw value;
  }

  Future<void> forgotPassword(String email) async {
    final value = await _api.post(ApiEndpoints.forgotPassword, {
      'email': email,
    });
    if (value is ApiError) throw value;
  }

  Future<void> resetPassword(String token, String newPassword) async {
    final value = await _api.post(ApiEndpoints.resetPassword, {
      'token': token,
      'newPassword': newPassword,
    });
    if (value is ApiError) throw value;
  }

  Future<UserModel> login(String email, String password) async {
    FitGuardRepository.instance.clearCaches();
    final value = await _api.post(ApiEndpoints.login, {
      'email': email,
      'password': password,
    });
    final data = _map(value);
    if (data['user'] is! Map) {
      throw ApiError(message: 'Login returned no user.');
    }
    final access = data['accessToken']?.toString() ?? '';
    final refresh = data['refreshToken']?.toString() ?? '';
    if (access.isEmpty || refresh.isEmpty) {
      throw ApiError(message: 'Login returned an invalid session.');
    }
    final user = UserModel.fromJson(
      Map<String, dynamic>.from(data['user'] as Map),
    );
    await PrefHelper.saveSession(
      accessToken: access,
      refreshToken: refresh,
      name: user.name,
      email: user.email,
      role: user.role,
      onboardingCompleted: user.onboardingCompleted,
    );
    return user;
  }

  Future<UserModel?> autoLogin() async {
    final token = await PrefHelper.getToken();
    if (token == null || token.isEmpty) return null;
    final value = await _api.get(ApiEndpoints.profile);
    if (value is ApiError) {
      if (value.statusCode == 401) {
        FitGuardRepository.instance.clearCaches();
        await PrefHelper.clearAll();
        return null;
      }
      throw value;
    }
    final data = _map(value);
    final source = data['user'] is Map
        ? Map<String, dynamic>.from(data['user'] as Map)
        : data;
    final role = await PrefHelper.getUserRole();
    final email = await PrefHelper.getUserEmail();
    final completed = await PrefHelper.hasCompletedOnboarding();
    final user = UserModel.fromJson({
      ...source,
      if (source['role'] == null) 'role': role,
      if (source['email'] == null) 'email': email,
      if (source['onboardingCompleted'] == null &&
          source['onboardingCompletedAt'] == null)
        'onboardingCompleted': completed,
    });
    await PrefHelper.setOnboardingCompleted(user.onboardingCompleted);
    return user;
  }

  Future<void> logout() async {
    try {
      final value = await _api.post(ApiEndpoints.logout, null);
      if (value is ApiError && value.statusCode != 401) throw value;
    } finally {
      FitGuardRepository.instance.clearCaches();
      await PrefHelper.clearAll();
    }
  }

  Future<void> deleteAccount() async {
    final value = await _api.delete(ApiEndpoints.myAccount);
    if (value is ApiError) throw value;
    FitGuardRepository.instance.clearCaches();
    await PrefHelper.clearAll();
  }

  Future<void> continueAsGuest() => PrefHelper.continueAsGuest();

  Map<String, dynamic> _map(dynamic value) {
    if (value is ApiError) throw value;
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw ApiError(message: 'Invalid response from FitGuard.');
  }
}
