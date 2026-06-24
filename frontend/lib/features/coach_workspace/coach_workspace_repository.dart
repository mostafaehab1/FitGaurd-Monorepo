import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/network/api_service.dart';

class CoachWorkspaceRepository {
  CoachWorkspaceRepository._();

  static final instance = CoachWorkspaceRepository._();
  final ApiService _api = ApiService();

  Future<Map<String, dynamic>> getProfile() async {
    final value = await _api.get(ApiEndpoints.myCoachProfile);
    if (value is ApiError) throw value;
    final map = _map(value);
    return _map(map['coach'] ?? map['profile'] ?? map);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String bio,
    required List<String> specialties,
    required List<String> areasOfExpertise,
    String? profileImageId,
  }) async {
    final value = await _api.patch(ApiEndpoints.myCoachProfile, {
      'bio': bio,
      'specialties': specialties,
      'areasOfExpertise': areasOfExpertise,
      if (profileImageId != null && profileImageId.isNotEmpty)
        'profileImageId': profileImageId,
    });
    if (value is ApiError) throw value;
    final map = _map(value);
    return _map(map['coach'] ?? map['profile'] ?? map);
  }

  Future<List<Map<String, dynamic>>> getSubscribers() async {
    final value = await _api.get(ApiEndpoints.myCoachSubscribers);
    if (value is ApiError) throw value;
    return _items(value, const [
      'subscribers',
      'items',
      'data',
    ]).whereType<Map>().map((item) => Map<String, dynamic>.from(item)).toList();
  }

  Future<Map<String, dynamic>> getSubscriberProgress(String userId) async {
    final value = await _api.get(
      '${ApiEndpoints.myCoachSubscribers}/$userId/progress',
    );
    if (value is ApiError) throw value;
    return _map(value);
  }

  Future<Map<String, dynamic>> assignPlan(Map<String, dynamic> body) async {
    final value = await _api.post(ApiEndpoints.coachPlan, body);
    if (value is ApiError) throw value;
    final map = _map(value);
    return _map(map['plan'] ?? map);
  }

  Future<Map<String, dynamic>> updatePlan(
    String id,
    Map<String, dynamic> body,
  ) async {
    final value = await _api.patch('plans/$id', body);
    if (value is ApiError) throw value;
    final map = _map(value);
    return _map(map['plan'] ?? map);
  }

  Map<String, dynamic> _map(dynamic value) {
    if (value is ApiError) throw value;
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw ApiError(message: 'Invalid response from FitGuard API.');
  }

  List<dynamic> _items(dynamic value, List<String> keys) {
    if (value is List) return value;
    final map = _map(value);
    for (final key in keys) {
      if (map[key] is List) return map[key] as List;
    }
    return const [];
  }
}
