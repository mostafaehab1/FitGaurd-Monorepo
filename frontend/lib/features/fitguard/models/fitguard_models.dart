// ============================================================
// FitGuard domain models — parsed from the live backend
// (https://fitguard-api.fly.dev). These mirror the JSON shapes
// returned by the API and expose exactly what the UI consumes.
//
// Parsing is intentionally tolerant (id|_id, snake_case macros,
// missing optional fields) so minor backend variations never crash
// the app. The backend remains the single source of truth for
// accuracy, injury-risk and plan generation.
// ============================================================

// ---- parse helpers ----------------------------------------------------------
int _int(dynamic v) =>
    v is num ? v.round() : int.tryParse(v?.toString() ?? '') ?? 0;
double _double(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse(v?.toString() ?? '') ?? 0;
num _num(dynamic v) => v is num ? v : num.tryParse(v?.toString() ?? '') ?? 0;
String _str(dynamic v) => v?.toString() ?? '';
bool _bool(dynamic v) => v is bool ? v : v?.toString() == 'true';
String _id(Map<String, dynamic> json) => _str(json['id'] ?? json['_id']);
String? _optId(dynamic v) {
  final s = v?.toString() ?? '';
  return s.isEmpty ? null : s;
}

Map<String, dynamic> _asMap(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};
List<Map<String, dynamic>> _mapList(dynamic v) => v is List
    ? v.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList()
    : const <Map<String, dynamic>>[];
List<String> _strList(dynamic v) =>
    v is List ? v.map((e) => e.toString()).toList() : const <String>[];

// ---- active plan ------------------------------------------------------------
class PlanAssignment {
  final String id;
  final String source; // 'ai' | 'coach'
  final String notes;
  final List<WorkoutDayPlan> days;
  final PlanNutrition nutrition;

  const PlanAssignment({
    required this.id,
    required this.source,
    required this.notes,
    required this.days,
    required this.nutrition,
  });

  factory PlanAssignment.fromJson(Map<String, dynamic> json) {
    final workout = _asMap(json['workout']);
    return PlanAssignment(
      id: _id(json),
      source: _str(json['source']),
      notes: _str(json['notes']).isNotEmpty
          ? _str(json['notes'])
          : _str(workout['notes']),
      days: (workout['weeklySchedule'] is List
              ? workout['weeklySchedule'] as List
              : const [])
          .whereType<Map>()
          .map((e) => WorkoutDayPlan.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      nutrition: PlanNutrition.fromJson(_asMap(json['nutrition'])),
    );
  }
}

class WorkoutDayPlan {
  final String dayOfWeek;
  final String focus;
  final bool rest;
  final List<PlanExerciseItem> items;

  const WorkoutDayPlan({
    required this.dayOfWeek,
    required this.focus,
    required this.rest,
    required this.items,
  });

  factory WorkoutDayPlan.fromJson(Map<String, dynamic> json) => WorkoutDayPlan(
        dayOfWeek: _str(json['dayOfWeek']),
        focus: _str(json['focus']),
        rest: _bool(json['rest']),
        items: (json['items'] is List ? json['items'] as List : const [])
            .whereType<Map>()
            .map((e) => PlanExerciseItem.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
}

class PlanExerciseItem {
  final String trackedKey;
  final String exerciseName;
  final int sets;
  final String reps; // "8-12"
  final int restSeconds;
  final String intensity;

  const PlanExerciseItem({
    required this.trackedKey,
    required this.exerciseName,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    required this.intensity,
  });

  factory PlanExerciseItem.fromJson(Map<String, dynamic> json) =>
      PlanExerciseItem(
        trackedKey: _str(json['trackedKey']),
        exerciseName: _str(json['exerciseName']),
        sets: _int(json['sets']),
        reps: _str(json['reps']),
        restSeconds: _int(json['restSeconds']),
        intensity: _str(json['intensity']),
      );
}

class PlanNutrition {
  final int dailyCalories;
  final int protein;
  final int carbs;
  final int fat;
  final num hydrationLiters;
  final String notes;
  final List<Meal> meals;

  const PlanNutrition({
    required this.dailyCalories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.hydrationLiters,
    required this.notes,
    required this.meals,
  });

  factory PlanNutrition.fromJson(Map<String, dynamic> json) {
    final mealsRaw = json['mealStructure'] ?? json['meals'];
    return PlanNutrition(
      dailyCalories: _int(json['dailyCalories']),
      protein: _int(json['protein_g'] ?? json['protein']),
      carbs: _int(json['carbs_g'] ?? json['carbs']),
      fat: _int(json['fat_g'] ?? json['fat']),
      hydrationLiters: _num(json['hydrationLiters']),
      notes: _str(json['notes']),
      meals: _mapList(mealsRaw).map(Meal.fromJson).toList(),
    );
  }

  static const _weekdayNames = [
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];

  // AI plans tag each meal with its weekday (a full 7-day plan); show only
  // today's meals. Legacy/fallback plans have no day tag, so we fall back to
  // returning the whole (single-day) structure.
  List<Meal> mealsFor(DateTime date) {
    if (meals.isEmpty) return meals;
    final today = _weekdayNames[(date.weekday - 1) % 7].toLowerCase();
    final todays = meals.where((m) => m.day.toLowerCase() == today).toList();
    return todays.isNotEmpty ? todays : meals;
  }
}

class Meal {
  final String meal; // English name
  final String nameAr; // Arabic name (optional)
  final String mealType; // breakfast / lunch / dinner / snack
  final String day; // weekday this meal belongs to (AI plans only)
  final String recipeDetails; // "120g chicken breast, 50g rice, ..."
  final String portion; // total serving size, e.g. "320g"
  final String guidance; // legacy free-text advice (fallback plans)
  final int approxCalories;
  final int protein;
  final int carbs;
  final int fat;
  final String healthNote;

  const Meal({
    required this.meal,
    required this.nameAr,
    required this.mealType,
    required this.day,
    required this.recipeDetails,
    required this.portion,
    required this.guidance,
    required this.approxCalories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.healthNote,
  });

  /// True when the AI supplied an exact-grams breakdown for this meal.
  bool get hasRecipe => recipeDetails.isNotEmpty;
  bool get hasMacros => protein > 0 || carbs > 0 || fat > 0;

  // Accepts both the backend's camelCase shape and the AI service's raw
  // snake_case, so the app survives either source.
  factory Meal.fromJson(Map<String, dynamic> json) => Meal(
        meal: _str(json['meal'] ?? json['name'] ?? json['name_en']),
        nameAr: _str(json['nameAr'] ?? json['name_ar']),
        mealType: _str(json['mealType'] ?? json['meal_type']),
        day: _str(json['day']),
        recipeDetails: _str(json['recipeDetails'] ?? json['recipe_details']),
        portion: _str(json['portion']),
        guidance: _str(json['guidance']),
        approxCalories: _int(json['approxCalories'] ?? json['calories']),
        protein: _int(json['protein'] ?? json['protein_g']),
        carbs: _int(json['carbs'] ?? json['carbs_g']),
        fat: _int(json['fat'] ?? json['fat_g']),
        healthNote: _str(json['healthNote'] ?? json['health_note']),
      );
}

// ---- exercise catalog -------------------------------------------------------
class ExerciseCatalogItem {
  final String id;
  final String trackedKey;
  final String name;
  final String type; // 'tracked' | 'guided'
  final String category;
  final String instructions;
  final String? demoMediaId;

  const ExerciseCatalogItem({
    required this.id,
    required this.trackedKey,
    required this.name,
    required this.type,
    required this.category,
    required this.instructions,
    required this.demoMediaId,
  });

  bool get isTracked => type == 'tracked';

  factory ExerciseCatalogItem.fromJson(Map<String, dynamic> json) =>
      ExerciseCatalogItem(
        id: _id(json),
        trackedKey: _str(json['trackedKey']),
        name: _str(json['name']),
        type: _str(json['type']),
        category: _str(json['category']),
        instructions: _str(json['instructions']),
        demoMediaId: _optId(json['demoMediaId']),
      );
}

// ---- progress ---------------------------------------------------------------
class ProgressSummaryData {
  final int completedWorkouts;
  final int totalReps;
  final int correctReps;
  final int wrongReps;
  final double accuracy;
  final int workoutsLast7Days;
  final List<MistakeCount> topMistakes;

  const ProgressSummaryData({
    required this.completedWorkouts,
    required this.totalReps,
    required this.correctReps,
    required this.wrongReps,
    required this.accuracy,
    required this.workoutsLast7Days,
    required this.topMistakes,
  });

  factory ProgressSummaryData.fromJson(Map<String, dynamic> json) =>
      ProgressSummaryData(
        completedWorkouts: _int(json['completedWorkouts']),
        totalReps: _int(json['totalReps']),
        correctReps: _int(json['correctReps']),
        wrongReps: _int(json['wrongReps']),
        accuracy: _double(json['accuracy']),
        workoutsLast7Days: _int(json['workoutsLast7Days']),
        topMistakes: _mapList(json['topMistakes'])
            .map((m) => MistakeCount(
                  key: _str(m['categoryKey'] ?? m['key']),
                  count: _int(m['count']),
                ))
            .toList(),
      );
}

class MistakeCount {
  final String key;
  final int count;
  const MistakeCount({required this.key, required this.count});
}

class RiskProfileData {
  final bool insufficientData;
  final int minSessions;
  final int sessionsConsidered;
  final List<RegionRisk> regions;
  final List<ExerciseRisk> exercises;
  final List<MistakeRisk> mistakeCategories;
  final double overallScore;
  final String overallBand;
  final String overallTrend;

  const RiskProfileData({
    required this.insufficientData,
    required this.minSessions,
    required this.sessionsConsidered,
    required this.regions,
    this.exercises = const [],
    this.mistakeCategories = const [],
    required this.overallScore,
    required this.overallBand,
    required this.overallTrend,
  });

  factory RiskProfileData.fromJson(Map<String, dynamic> json) {
    final insufficient = _str(json['status']) == 'insufficient_data';
    final risk = _asMap(json['risk']);
    final overall = _asMap(risk['overall']);
    return RiskProfileData(
      insufficientData: insufficient,
      minSessions: _int(json['minSessions']),
      sessionsConsidered: _int(
        json['sessionsConsidered'] ?? risk['sessionsConsidered'],
      ),
      regions: _mapList(risk['byBodyRegion'])
          .map((e) => RegionRisk.fromJson(e))
          .toList(),
      overallScore: _double(overall['score']),
      overallBand: _str(overall['band']),
      overallTrend: _str(overall['trend']),
      exercises: _mapList(risk['byExercise'])
          .map((e) => ExerciseRisk.fromJson(e))
          .toList(),
      mistakeCategories: _mapList(risk['byMistakeCategory'])
          .map((e) => MistakeRisk.fromJson(e))
          .toList(),
    );
  }
}

class ExerciseRisk {
  final String trackedKey;
  final int recentMistakeCount;
  final String regionBand;

  const ExerciseRisk({
    required this.trackedKey,
    required this.recentMistakeCount,
    required this.regionBand,
  });

  factory ExerciseRisk.fromJson(Map<String, dynamic> json) => ExerciseRisk(
        trackedKey: _str(json['trackedKey']),
        recentMistakeCount: _int(json['recentMistakeCount']),
        regionBand: _str(json['regionBand']),
      );
}

class MistakeRisk {
  final String categoryKey;
  final int recentCount;
  final String regionBand;

  const MistakeRisk({
    required this.categoryKey,
    required this.recentCount,
    required this.regionBand,
  });

  factory MistakeRisk.fromJson(Map<String, dynamic> json) => MistakeRisk(
        categoryKey: _str(json['categoryKey']),
        recentCount: _int(json['recentCount']),
        regionBand: _str(json['regionBand']),
      );
}

class RegionRisk {
  final String region;
  final String band;
  final String trend;
  final double score;

  const RegionRisk({
    required this.region,
    required this.band,
    required this.trend,
    required this.score,
  });

  factory RegionRisk.fromJson(Map<String, dynamic> json) => RegionRisk(
        region: _str(json['region']),
        band: _str(json['band']),
        trend: _str(json['trend']),
        score: _double(json['score']),
      );
}

class RiskAlert {
  final String region;
  final String band;
  final String cue;
  final double score;

  const RiskAlert({
    required this.region,
    required this.band,
    required this.cue,
    required this.score,
  });

  factory RiskAlert.fromJson(Map<String, dynamic> json) => RiskAlert(
        region: _str(json['region']),
        band: _str(json['band']),
        cue: _str(json['cue'] ?? json['note']),
        score: _double(json['score']),
      );
}

class TrendPoint {
  final double value;
  final DateTime? takenAt;
  const TrendPoint({required this.value, required this.takenAt});

  factory TrendPoint.fromJson(Map<String, dynamic> json) => TrendPoint(
        value: _double(json['value']),
        takenAt: DateTime.tryParse(_str(json['takenAt'])),
      );
}

// ---- notifications ----------------------------------------------------------
class NotificationData {
  final String id;
  final String type;
  final String title;
  final String body;
  final bool read;

  const NotificationData({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.read,
  });

  factory NotificationData.fromJson(Map<String, dynamic> json) =>
      NotificationData(
        id: _id(json),
        type: _str(json['type']),
        title: _str(json['title']),
        body: _str(json['body']),
        read: _bool(json['read']),
      );
}

// ---- coaches & subscription -------------------------------------------------
class CoachData {
  final String id;
  final String name;
  final String bio;
  final double rating;
  final int ratingCount;
  final List<String> specialties;
  final String? profileMediaId;
  final String? profileImage;

  const CoachData({
    required this.id,
    required this.name,
    required this.bio,
    required this.rating,
    required this.ratingCount,
    required this.specialties,
    required this.profileMediaId,
    required this.profileImage,
  });

  factory CoachData.fromJson(Map<String, dynamic> json) {
    final name = _str(json['name']);
    return CoachData(
      id: _id(json),
      name: name.isEmpty ? 'FitGuard coach' : name,
      bio: _str(json['bio']),
      rating: _double(json['ratingAvg'] ?? json['rating']),
      ratingCount: _int(json['ratingCount']),
      specialties: _strList(json['specialties']),
      profileMediaId: _optId(json['profileImageId'] ?? json['profileMediaId']),
      profileImage: _optId(json['profileImage'] ?? json['profileImageUrl']),
    );
  }
}

class SubscriptionData {
  final String id;
  final String coachId;
  final String status;
  final DateTime? endDate;

  const SubscriptionData({
    required this.id,
    required this.coachId,
    required this.status,
    required this.endDate,
  });

  bool get isActive => status == 'active';

  factory SubscriptionData.fromJson(Map<String, dynamic> json) =>
      SubscriptionData(
        id: _id(json),
        coachId: _str(json['coachId']),
        status: _str(json['status']).isEmpty ? 'active' : _str(json['status']),
        endDate: DateTime.tryParse(_str(json['endDate'])),
      );
}

// ---- workout session result (server-computed) -------------------------------
class SessionResult {
  final int totalReps;
  final int correctReps;
  final int wrongReps;
  final double accuracy;
  final RiskAlert? riskAlert;

  const SessionResult({
    required this.totalReps,
    required this.correctReps,
    required this.wrongReps,
    required this.accuracy,
    required this.riskAlert,
  });

  factory SessionResult.fromJson(Map<String, dynamic> response) {
    final session = _asMap(response['session']);
    final summary = _asMap(session['summary']);
    final alert = response['riskAlert'];
    return SessionResult(
      totalReps: _int(summary['totalReps']),
      correctReps: _int(summary['correctReps']),
      wrongReps: _int(summary['wrongReps']),
      accuracy: _double(summary['accuracy']),
      riskAlert: alert is Map
          ? RiskAlert.fromJson(Map<String, dynamic>.from(alert))
          : null,
    );
  }
}
