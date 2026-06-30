import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/network/api_service.dart';

class AdminRepository {
  AdminRepository._();
  static final instance = AdminRepository._();

  final ApiService _api = ApiService();

  Future<Map<String, dynamic>> getDashboard() =>
      _getMap(ApiEndpoints.adminDashboard);

  Future<List<Map<String, dynamic>>> getAtRiskUsers({
    String band = 'elevated',
  }) => _getList(
    ApiEndpoints.adminAtRiskUsers,
    query: {'band': band},
    keys: const ['atRiskUsers', 'items', 'data'],
  );

  Future<void> acknowledgeAtRiskUser(
    String userId, {
    bool acknowledged = true,
  }) => _patch(
    '${ApiEndpoints.adminAtRiskUsers}/$userId/acknowledge',
    {'acknowledged': acknowledged},
  );

  Future<void> notifyAtRiskUser(String userId, String message) => _post(
    '${ApiEndpoints.adminAtRiskUsers}/$userId/notify',
    {'message': message},
  );

  Future<List<Map<String, dynamic>>> getUsers({
    int page = 1,
    int limit = 20,
    String? search,
    String? role,
  }) => _getList(
    ApiEndpoints.adminUsers,
    query: {
      'page': page,
      'limit': limit,
      if (search != null && search.isNotEmpty) 'search': search,
      if (role != null && role.isNotEmpty) 'role': role,
    },
    keys: const ['users', 'items', 'data'],
  );

  Future<Map<String, dynamic>> getUser(String id) =>
      _getMap('${ApiEndpoints.adminUsers}/$id');

  Future<void> updateUserRole(String id, String role) =>
      _patch('${ApiEndpoints.adminUsers}/$id/role', {'role': role});

  Future<void> updateUserStatus(String id, bool disabled) =>
      _patch('${ApiEndpoints.adminUsers}/$id/status', {'disabled': disabled});

  Future<void> deleteUser(String id) =>
      _delete('${ApiEndpoints.adminUsers}/$id');

  Future<List<Map<String, dynamic>>> getCoachApplications() => _getList(
    ApiEndpoints.adminCoachApplications,
    keys: const ['applications', 'items', 'data'],
  );

  Future<void> decideCoachApplication({
    required String id,
    required String decision,
    String note = '',
  }) => _patch('${ApiEndpoints.adminCoachApplications}/$id', {
    'decision': decision,
    'note': note,
  });

  Future<List<Map<String, dynamic>>> getMistakes() => _getList(
    ApiEndpoints.adminMistakes,
    keys: const ['mistakes', 'categories', 'items', 'data'],
  );

  Future<void> createMistake(Map<String, dynamic> body) =>
      _post(ApiEndpoints.adminMistakes, body);

  Future<List<Map<String, dynamic>>> getExercises() => _getList(
    ApiEndpoints.exercises,
    keys: const ['exercises', 'items', 'data'],
  );

  Future<Map<String, dynamic>?> createExercise(
    AdminExerciseDraft draft,
  ) async {
    final value = await _api.post(ApiEndpoints.exercises, draft.toJson());
    if (value is ApiError) throw value;
    if (value is! Map) return null;
    final map = Map<String, dynamic>.from(value);
    for (final key in const ['exercise', 'data']) {
      if (map[key] is Map) {
        final exercise = Map<String, dynamic>.from(map[key] as Map);
        if (_looksLikeExercise(exercise)) return exercise;
      }
    }
    return _looksLikeExercise(map) ? map : null;
  }

  Future<void> updateExerciseActive(String id, bool isActive) =>
      _patch('${ApiEndpoints.exercises}/$id', {'isActive': isActive});

  Future<Map<String, dynamic>> _getMap(String path) async {
    final value = await _api.get(path);
    if (value is ApiError) throw value;
    final map = _map(value);
    for (final key in const ['data', 'dashboard', 'user']) {
      if (map[key] is Map) return Map<String, dynamic>.from(map[key] as Map);
    }
    return map;
  }

  Future<List<Map<String, dynamic>>> _getList(
    String path, {
    Map<String, dynamic>? query,
    required List<String> keys,
  }) async {
    final value = await _api.get(path, query: query);
    if (value is ApiError) throw value;
    final items = value is List
        ? value
        : keys
                  .map((key) => _map(value)[key])
                  .firstWhere((item) => item is List, orElse: () => const [])
              as List;
    return items
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> _post(String path, Map<String, dynamic> body) async {
    final value = await _api.post(path, body);
    if (value is ApiError) throw value;
  }

  Future<void> _patch(String path, Map<String, dynamic> body) async {
    final value = await _api.patch(path, body);
    if (value is ApiError) throw value;
  }

  Future<void> _delete(String path) async {
    final value = await _api.delete(path);
    if (value is ApiError) throw value;
  }

  Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : const {};

  bool _looksLikeExercise(Map<String, dynamic> value) =>
      value.containsKey('name') &&
      (value.containsKey('id') ||
          value.containsKey('_id') ||
          value.containsKey('trackedKey'));
}

class AdminExerciseDraft {
  final String name;
  final String type;
  final String instructions;
  final String trackedKey;
  final List<String> supportedMistakes;

  const AdminExerciseDraft({
    required this.name,
    required this.type,
    required this.instructions,
    required this.trackedKey,
    required this.supportedMistakes,
  });

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'type': type,
    'instructions': instructions.trim(),
    if (trackedKey.isNotEmpty) 'trackedKey': trackedKey,
    'supportedMistakes': List<String>.unmodifiable(supportedMistakes),
  };

  Map<String, dynamic> toLocalExercise() => {
    ...toJson(),
    'isActive': true,
  };

  static String normalizeKey(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'\s+'), '_')
      .replaceAll(RegExp(r'[^a-z0-9_]'), '')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceAll(RegExp(r'^_+|_+$'), '');
}
