import 'package:dio/dio.dart';
import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/network/api_service.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';

/// Central data layer for the FitGuard app. Every screen talks to the live
/// backend through this single singleton so caching and error handling stay
/// consistent. The backend (https://fitguard-api.fly.dev) is authoritative for
/// accuracy, injury-risk and plan generation — this layer never computes them.
class FitGuardRepository {
  FitGuardRepository._();
  static final FitGuardRepository instance = FitGuardRepository._();

  final ApiService _api = ApiService();

  // ---- lightweight in-memory caches -----------------------------------------
  PlanAssignment? _plan;
  bool _planLoaded = false;
  List<ExerciseCatalogItem>? _exercises;
  Map<String, dynamic>? _cvConfig;

  /// Clears every cache. Called on login/logout so one user never sees
  /// another user's plan, exercises or CV config.
  void clearCaches() {
    _plan = null;
    _planLoaded = false;
    _exercises = null;
    _cvConfig = null;
  }

  /// Drops the exercise/CV caches after an admin edits the catalog.
  void invalidateExerciseCache() {
    _exercises = null;
    _cvConfig = null;
  }

  // ---- active plan ----------------------------------------------------------
  Future<PlanAssignment?> getMyPlan({bool refresh = false}) async {
    if (!refresh && _planLoaded) return _plan;
    final data = _map(await _api.get(ApiEndpoints.myPlan));
    _plan = _planFrom(data['plan']);
    _planLoaded = true;
    return _plan;
  }

  /// Manual regeneration of the AI plan (normally auto-created at onboarding).
  Future<PlanAssignment?> generateAiPlan() async {
    final data = _map(await _api.post(ApiEndpoints.aiPlan, null));
    _plan = _planFrom(data['plan']);
    _planLoaded = true;
    return _plan;
  }

  PlanAssignment? _planFrom(dynamic plan) => plan is Map
      ? PlanAssignment.fromJson(Map<String, dynamic>.from(plan))
      : null;

  // ---- blood work ------------------------------------------------------------
  Future<Map<String, dynamic>> getBloodWork() async {
    final data = _map(await _api.get(ApiEndpoints.bloodWork));
    final bw = data['bloodWork'];
    return bw is Map ? Map<String, dynamic>.from(bw) : <String, dynamic>{};
  }

  Future<bool> updateBloodWork(Map<String, dynamic> values) async {
    final data = _map(await _api.put(ApiEndpoints.bloodWork, values));
    final regenerated = data['planRegenerated'] == true;
    if (regenerated) {
      _plan = null;
      _planLoaded = false;
    }
    return regenerated;
  }

  // ---- exercise catalog & CV config -----------------------------------------
  Future<List<ExerciseCatalogItem>> getExercises({String? type}) async {
    final all = _exercises ??= await _fetchExercises();
    if (type == null || type.isEmpty) return all;
    return all.where((e) => e.type == type).toList();
  }

  Future<List<ExerciseCatalogItem>> _fetchExercises() async {
    final data = _map(await _api.get(ApiEndpoints.exercises));
    return _list(data['exercises'])
        .map(ExerciseCatalogItem.fromJson)
        .toList();
  }

  /// CV thresholds keyed by trackedKey, fed straight into the on-device engine.
  ///
  /// The backend shape is `{ trackedKey: { type, thresholds: {...} } }`. The
  /// form engines expect the *thresholds* map directly (they read `down_angle`,
  /// `up_angle`, … at the top level), so we unwrap `.thresholds` here. Passing
  /// the wrapper instead makes every threshold default to 0, which silently
  /// breaks rep counting (the state machine never leaves the start position).
  Future<Map<String, dynamic>> getCvConfig() async {
    if (_cvConfig != null) return _cvConfig!;
    final data = _map(await _api.get(ApiEndpoints.cvConfig));
    final config = data['config'];
    final result = <String, dynamic>{};
    if (config is Map) {
      config.forEach((key, value) {
        if (value is Map && value['thresholds'] is Map) {
          result['$key'] = Map<String, dynamic>.from(
            value['thresholds'] as Map,
          );
        } else if (value is Map) {
          // Older/flat shape — use as-is.
          result['$key'] = Map<String, dynamic>.from(value);
        }
      });
    }
    _cvConfig = result;
    return _cvConfig!;
  }

  // ---- workout sessions -----------------------------------------------------
  Future<SessionResult> submitTrackedSession({
    required String dayFocus,
    required DateTime startedAt,
    required DateTime endedAt,
    required List<Map<String, dynamic>> efforts,
  }) async {
    final response = _map(await _api.post(ApiEndpoints.sessions, {
      'source': 'device_cv',
      'dayFocus': dayFocus,
      'startedAt': startedAt.toUtc().toIso8601String(),
      'endedAt': endedAt.toUtc().toIso8601String(),
      'efforts': efforts,
    }));
    return SessionResult.fromJson(response);
  }

  Future<SessionResult> markGuidedComplete({
    required String dayFocus,
    required String trackedKey,
  }) async {
    final response = _map(await _api.post(ApiEndpoints.sessions, {
      'source': 'manual',
      'dayFocus': dayFocus,
      'endedAt': DateTime.now().toUtc().toIso8601String(),
      'efforts': [
        {'trackedKey': trackedKey, 'setsCompleted': 1, 'tracked': false},
      ],
    }));
    return SessionResult.fromJson(response);
  }

  Future<List<Map<String, dynamic>>> getSessions() async {
    final data = _map(await _api.get(ApiEndpoints.sessions));
    return _list(data['sessions']);
  }

  Future<Map<String, dynamic>> getSession(String id) async {
    final data = _map(await _api.get('${ApiEndpoints.sessions}/$id'));
    final session = data['session'];
    return session is Map
        ? Map<String, dynamic>.from(session)
        : <String, dynamic>{};
  }

  // ---- progress -------------------------------------------------------------
  Future<ProgressSummaryData> getProgressSummary() async {
    final data = _map(await _api.get(ApiEndpoints.progressSummary));
    return ProgressSummaryData.fromJson(_sub(data, 'summary'));
  }

  Future<RiskProfileData> getRisk() async {
    final data = _map(await _api.get(ApiEndpoints.progressRisk));
    return RiskProfileData.fromJson(data);
  }

  Future<List<TrendPoint>> getTrends(String metric) async {
    final data = _map(
      await _api.get(ApiEndpoints.progressTrends, query: {'metric': metric}),
    );
    return _list(data['series']).map(TrendPoint.fromJson).toList();
  }

  // ---- notifications --------------------------------------------------------
  Future<List<NotificationData>> getNotifications({bool unread = false}) async {
    final data = _map(
      await _api.get(
        ApiEndpoints.notifications,
        query: unread ? {'unread': 'true'} : null,
      ),
    );
    return _list(data['notifications'])
        .map(NotificationData.fromJson)
        .toList();
  }

  Future<void> markNotificationRead(String id) async =>
      _ensure(await _api.patch('${ApiEndpoints.notifications}/$id/read', null));

  Future<void> markAllNotificationsRead() async =>
      _ensure(await _api.patch('${ApiEndpoints.notifications}/read-all', null));

  Future<void> deleteNotification(String id) async =>
      _ensure(await _api.delete('${ApiEndpoints.notifications}/$id'));

  Future<void> clearNotifications() async =>
      _ensure(await _api.delete(ApiEndpoints.notifications));

  // ---- coaches --------------------------------------------------------------
  Future<List<CoachData>> getCoaches() async {
    final data = _map(await _api.get(ApiEndpoints.coaches));
    return _list(data['coaches']).map(CoachData.fromJson).toList();
  }

  Future<CoachData> getCoach(String id) async {
    final data = _map(await _api.get('${ApiEndpoints.coaches}/$id'));
    return CoachData.fromJson(_sub(data, 'coach'));
  }

  Future<List<Map<String, dynamic>>> getCoachReviews(String coachId) async {
    final data =
        _map(await _api.get('${ApiEndpoints.coaches}/$coachId/reviews'));
    return _list(data['reviews']);
  }

  Future<List<Map<String, dynamic>>> getCoachTransformations(
    String coachId,
  ) async {
    final data = _map(
      await _api.get('${ApiEndpoints.coaches}/$coachId/transformations'),
    );
    return _list(data['transformations']);
  }

  Future<void> createCoachReview({
    required String coachId,
    required int rating,
    required String comment,
  }) async =>
      _ensure(await _api.post('${ApiEndpoints.coaches}/$coachId/reviews', {
        'rating': rating,
        'comment': comment,
      }));

  Future<void> deleteCoachReview(String coachId, String reviewId) async =>
      _ensure(
        await _api.delete('${ApiEndpoints.coaches}/$coachId/reviews/$reviewId'),
      );

  Future<void> applyAsCoach({
    required String fullName,
    required String phone,
    required String nationalIdNumber,
    required String bio,
    required List<String> specialties,
    required int yearsExperience,
    required String governmentIdMediaId,
    required List<String> certificationMediaIds,
  }) async =>
      _ensure(await _api.post(ApiEndpoints.coachApplications, {
        'fullName': fullName,
        'phone': phone,
        'nationalIdNumber': nationalIdNumber,
        'bio': bio,
        'specialties': specialties,
        'yearsExperience': yearsExperience,
        'governmentIdMediaId': governmentIdMediaId,
        'certificationMediaIds': certificationMediaIds,
      }));

  // ---- coach workspace: transformations -------------------------------------
  Future<void> addTransformation({
    required String title,
    required String description,
    required String beforeMediaId,
    required String afterMediaId,
    required int durationWeeks,
  }) async =>
      _ensure(await _api.post(ApiEndpoints.myCoachTransformations, {
        'title': title,
        'description': description,
        'beforeMediaId': beforeMediaId,
        'afterMediaId': afterMediaId,
        'durationWeeks': durationWeeks,
      }));

  Future<void> deleteTransformation(String id) async => _ensure(
        await _api.delete('${ApiEndpoints.myCoachTransformations}/$id'),
      );

  // ---- subscriptions --------------------------------------------------------
  Future<SubscriptionData?> getSubscription() async {
    final data = _map(await _api.get(ApiEndpoints.mySubscription));
    final sub = data['subscription'];
    return sub is Map
        ? SubscriptionData.fromJson(Map<String, dynamic>.from(sub))
        : null;
  }

  Future<void> subscribe(String coachId) async {
    _ensure(await _api.post(ApiEndpoints.subscriptions, {'coachId': coachId}));
    _planLoaded = false; // coach may author a plan that replaces the AI one
  }

  Future<void> cancelSubscription() async {
    _ensure(await _api.delete(ApiEndpoints.mySubscription));
    _planLoaded = false;
  }

  // ---- media ----------------------------------------------------------------
  Future<String> uploadMedia(String filePath, String kind) async {
    final form = FormData.fromMap({
      'kind': kind,
      'file': await MultipartFile.fromFile(filePath),
    });
    final data = _map(await _api.postMultipart(ApiEndpoints.media, form));
    final id = data['mediaId'] ??
        data['id'] ??
        (data['media'] is Map
            ? (data['media']['id'] ?? data['media']['_id'])
            : null);
    if (id == null || id.toString().isEmpty) {
      throw ApiError(message: 'Upload failed: no media id was returned.');
    }
    return id.toString();
  }

  Future<void> deleteMedia(String mediaId) async =>
      _ensure(await _api.delete('${ApiEndpoints.media}/$mediaId'));

  // ---- shared helpers -------------------------------------------------------
  Map<String, dynamic> _map(dynamic value) {
    if (value is ApiError) throw value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw ApiError(message: 'Unexpected response from FitGuard.');
  }

  Map<String, dynamic> _sub(Map<String, dynamic> data, String key) {
    final value = data[key];
    return value is Map
        ? Map<String, dynamic>.from(value)
        : <String, dynamic>{};
  }

  List<Map<String, dynamic>> _list(dynamic value) => value is List
      ? value.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
      : const <Map<String, dynamic>>[];

  void _ensure(dynamic value) {
    if (value is ApiError) throw value;
  }
}
