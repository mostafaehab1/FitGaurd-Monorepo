import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/features/admin/admin_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('uses the single production API root', () {
    expect(ApiEndpoints.baseUrl, 'https://fitguard-api.fly.dev/api/');
  });

  test('parses backend-owned workout summary values', () {
    final result = SessionResult.fromJson({
      'session': {
        'id': 'session-1',
        'summary': {
          'totalReps': 12,
          'correctReps': 10,
          'wrongReps': 2,
          'accuracy': 0.8333,
        },
      },
      'riskAlert': {
        'bodyRegion': 'Knee',
        'riskBand': 'moderate',
        'message': 'Keep your knees aligned.',
      },
    });

    expect(result.totalReps, 12);
    expect(result.correctReps, 10);
    expect(result.wrongReps, 2);
    expect(result.accuracy, closeTo(0.8333, 0.0001));
    expect(result.riskAlert?.region, 'Knee');
  });

  testWidgets('renders the reusable premium loading skeleton', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: DashboardSkeleton())),
    );

    expect(find.byType(AppShimmer), findsOneWidget);
    expect(find.byType(SkeletonBox), findsWidgets);
  });

  testWidgets('renders the user-friendly no internet state', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: NoInternetState(onRetry: () async {})),
      ),
    );

    expect(find.text('No internet connection'), findsOneWidget);
    expect(find.text('Check your connection and try again.'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);
  });

  test('normalizes and serializes the admin exercise contract', () {
    final draft = AdminExerciseDraft(
      name: ' Goblet Squat ',
      type: 'tracked',
      instructions: ' Keep the chest tall. ',
      trackedKey: AdminExerciseDraft.normalizeKey(' Goblet Squat! '),
      supportedMistakes: const ['knee_valgus'],
    );

    expect(draft.toJson(), {
      'name': 'Goblet Squat',
      'type': 'tracked',
      'instructions': 'Keep the chest tall.',
      'trackedKey': 'goblet_squat',
      'supportedMistakes': ['knee_valgus'],
    });
  });

  test('guided exercise payload never sends an empty tracked key', () {
    const draft = AdminExerciseDraft(
      name: 'Mobility Flow',
      type: 'guided',
      instructions: 'Move slowly.',
      trackedKey: '',
      supportedMistakes: [],
    );

    expect(draft.toJson().containsKey('trackedKey'), isFalse);
    expect(draft.toJson()['supportedMistakes'], isA<List<String>>());
  });

  test('prefers the generated weekly nutrition plan over legacy meals', () {
    final plan = PlanAssignment.fromJson({
      'id': 'plan-2',
      'nutrition': {
        'dailyCalories': 3610,
        'mealStructure': [
          {'meal': 'Breakfast', 'guidance': 'Old guidance'},
        ],
        'weekly_plan': {
          'Monday': [
            {
              'meal_type': 'breakfast',
              'name_en': 'Ful Medames',
              'portion': '250g fava beans',
              'calories': 584,
              'protein': 30,
              'carbs': 80,
              'fat': 20,
            },
          ],
        },
      },
    });

    final mondayMeals = plan.nutrition.mealsFor(DateTime(2026, 6, 22));
    expect(mondayMeals, hasLength(1));
    expect(mondayMeals.single.meal, 'Ful Medames');
    expect(mondayMeals.single.guidance, contains('250g fava beans'));
  });
}
