import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/network/api_service.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:flutter/foundation.dart';

class UserProfile {
  final String name;
  final int? age;
  final double? heightCm;
  final double? weightKg;
  final String goal;
  final String experienceLevel;
  final String activityLevel;
  final int? daysPerWeek;
  final int? mealsPerDay;
  final String dietaryPreference;
  final List<String> limitations;

  const UserProfile({
    required this.name,
    this.age,
    this.heightCm,
    this.weightKg,
    required this.goal,
    required this.experienceLevel,
    required this.activityLevel,
    this.daysPerWeek,
    this.mealsPerDay,
    required this.dietaryPreference,
    required this.limitations,
  });

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final root = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : json;
    final source = root['profile'] is Map
        ? Map<String, dynamic>.from(root['profile'] as Map)
        : root;
    return UserProfile(
      name: (source['name'] ?? 'FitGuard Athlete').toString(),
      age: _int(source['age']),
      heightCm: _double(source['heightCm']),
      weightKg: _double(source['weightKg']),
      goal: (source['goal'] ?? '').toString(),
      experienceLevel: (source['experienceLevel'] ?? '').toString(),
      activityLevel: (source['activityLevel'] ?? '').toString(),
      daysPerWeek: _int(source['daysPerWeek']),
      mealsPerDay: _int(source['mealsPerDay']),
      dietaryPreference: (source['dietaryPreference'] ?? '').toString(),
      limitations: source['limitations'] is List
          ? (source['limitations'] as List).map((e) => e.toString()).toList()
          : const [],
    );
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    if (age != null) 'age': age,
    if (heightCm != null) 'heightCm': heightCm,
    if (weightKg != null) 'weightKg': weightKg,
    if (goal.isNotEmpty) 'goal': goal,
    if (experienceLevel.isNotEmpty) 'experienceLevel': experienceLevel,
    if (activityLevel.isNotEmpty) 'activityLevel': activityLevel,
    if (daysPerWeek != null) 'daysPerWeek': daysPerWeek,
    if (mealsPerDay != null) 'mealsPerDay': mealsPerDay,
    if (dietaryPreference.isNotEmpty) 'dietaryPreference': dietaryPreference,
    'limitations': limitations,
  };

  UserProfile copyWith({String? name, double? heightCm, double? weightKg}) =>
      UserProfile(
        name: name ?? this.name,
        age: age,
        heightCm: heightCm ?? this.heightCm,
        weightKg: weightKg ?? this.weightKg,
        goal: goal,
        experienceLevel: experienceLevel,
        activityLevel: activityLevel,
        daysPerWeek: daysPerWeek,
        mealsPerDay: mealsPerDay,
        dietaryPreference: dietaryPreference,
        limitations: limitations,
      );
}

class ProfileRepository {
  static final revision = ValueNotifier<int>(0);
  final ApiService _api = ApiService();

  Future<UserProfile> getProfile() async {
    final value = await _api.get(ApiEndpoints.profile);
    if (value is ApiError) throw value;
    if (value is! Map) throw ApiError(message: 'Invalid profile response.');
    return UserProfile.fromJson(Map<String, dynamic>.from(value));
  }

  Future<UserProfile> updateProfile(
    UserProfile profile, {
    bool notifyListeners = true,
  }) async {
    final value = await _api.patch(ApiEndpoints.profile, profile.toJson());
    if (value is ApiError) throw value;
    final saved = value is Map
        ? UserProfile.fromJson(Map<String, dynamic>.from(value))
        : profile;
    await PrefHelper.updateIdentity(name: saved.name);
    await PrefHelper.saveUserInfo(saved.toJson());
    if (notifyListeners) notifyChanged();
    return saved;
  }

  static void notifyChanged() => revision.value++;
}

int? _int(dynamic value) =>
    value is num ? value.round() : int.tryParse(value?.toString() ?? '');
double? _double(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '');
