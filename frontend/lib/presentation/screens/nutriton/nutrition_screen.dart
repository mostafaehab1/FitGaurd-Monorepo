import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/features/profile/profile_repository.dart';
import 'package:fit_guard_app/presentation/screens/nutriton/blood_work_screen.dart';
import 'package:flutter/material.dart';
import 'package:fit_guard_app/shared/loading_states.dart';

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});
  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> {
  PlanAssignment? _cached;
  bool _hasLoaded = false;
  bool _regenerating = false;
  late Future<PlanAssignment?> _future = _loadPlan();

  Future<PlanAssignment?> _loadPlan({bool refresh = false}) async {
    final plan = await FitGuardRepository.instance.getMyPlan(refresh: refresh);
    _cached = plan;
    _hasLoaded = true;
    return plan;
  }

  @override
  void initState() {
    super.initState();
    ProfileRepository.revision.addListener(_reloadPlan);
  }

  @override
  void dispose() {
    ProfileRepository.revision.removeListener(_reloadPlan);
    super.dispose();
  }

  void _reloadPlan() {
    if (!mounted) return;
    setState(() {
      _future = _loadPlan();
    });
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _loadPlan(refresh: true);
    });
    try {
      await _future;
    } catch (_) {}
  }

  Future<void> _regenerate() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Regenerate plan?'),
        content: const Text(
          'This builds a fresh AI workout & meal plan from your current '
          'profile and replaces the active one.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Regenerate'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    setState(() => _regenerating = true);
    try {
      final plan = await FitGuardRepository.instance.generateAiPlan();
      if (!mounted) return;
      setState(() {
        _cached = plan;
        _hasLoaded = true;
        _future = Future.value(plan);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Fresh plan generated.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Couldn’t regenerate the plan. Please try again.'),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _regenerating = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      title: const Text('Nutrition'),
      actions: [
        IconButton(
          tooltip: 'Regenerate AI plan',
          icon: _regenerating
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.autorenew),
          onPressed: _regenerating ? null : _regenerate,
        ),
      ],
    ),
    body: FutureBuilder<PlanAssignment?>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !_hasLoaded) {
          return OfflineAwareLoading(
            onRetry: _refresh,
            skeleton: const PlanSkeleton(),
          );
        }
        if (snapshot.hasError && !_hasLoaded) {
          return DataErrorState(error: snapshot.error, onRetry: _refresh);
        }
        final plan = snapshot.data ?? _cached;
        if (plan == null) {
          return const Center(child: Text('No active nutrition plan.'));
        }
        final nutrition = plan.nutrition;
        final meals = nutrition.mealsFor(DateTime.now());
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                color: AppColors.cardBackground,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('DAILY TARGET'),
                    Text(
                      '${nutrition.dailyCalories} kcal',
                      style: const TextStyle(
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Wrap(
                      spacing: 8,
                      children: [
                        Chip(label: Text('Protein ${nutrition.protein}g')),
                        Chip(label: Text('Carbs ${nutrition.carbs}g')),
                        Chip(label: Text('Fat ${nutrition.fat}g')),
                        Chip(
                          label: Text('Water ${nutrition.hydrationLiters}L'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _BloodWorkCard(onUpdated: _refresh),
              const SizedBox(height: 16),
              if (meals.isEmpty)
                const Text('No meals in the active plan.')
              else
                ...meals.map(_mealCard),
              if (nutrition.notes.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text(nutrition.notes),
                ),
            ],
          ),
        );
      },
    ),
  );

  Widget _mealCard(Meal meal) => Card(
    color: AppColors.cardBackground,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.only(top: 2, right: 10),
                child: Icon(Icons.restaurant_menu, size: 20),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (meal.mealType.isNotEmpty)
                      Text(
                        _mealTypeLabel(meal.mealType).toUpperCase(),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    Text(
                      meal.meal,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (meal.nameAr.isNotEmpty)
                      Text(
                        meal.nameAr,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                  ],
                ),
              ),
              if (meal.approxCalories > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text(
                    '${meal.approxCalories} kcal',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
            ],
          ),
          if (meal.hasRecipe) ...[
            const SizedBox(height: 10),
            Text(
              meal.recipeDetails,
              style: const TextStyle(color: AppColors.textPrimary, height: 1.4),
            ),
          ] else if (meal.guidance.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              meal.guidance,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
          if (meal.portion.isNotEmpty || meal.hasMacros) ...[
            const SizedBox(height: 10),
            Text(
              [
                if (meal.portion.isNotEmpty) 'Portion ${meal.portion}',
                if (meal.protein > 0) 'Protein ${meal.protein}g',
                if (meal.carbs > 0) 'Carbs ${meal.carbs}g',
                if (meal.fat > 0) 'Fat ${meal.fat}g',
              ].join('  •  '),
              style: const TextStyle(
                color: AppColors.secondary,
                fontSize: 13,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          if (meal.healthNote.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              meal.healthNote,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontStyle: FontStyle.italic,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    ),
  );

  String _mealTypeLabel(String value) => value
      .split('_')
      .where((part) => part.isNotEmpty)
      .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}

class _BloodWorkCard extends StatelessWidget {
  final VoidCallback onUpdated;
  const _BloodWorkCard({required this.onUpdated});

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: () async {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => const BloodWorkScreen()),
      );
      if (result == true) onUpdated();
    },
    borderRadius: BorderRadius.circular(12),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.primary.withValues(alpha: 0.08),
            AppColors.primary.withValues(alpha: 0.03),
          ],
        ),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: AppColors.primary.withValues(alpha: 0.2),
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.biotech_outlined,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Personalize with blood work',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                SizedBox(height: 2),
                Text(
                  'Upload your lab results for a nutrition plan '
                  'tailored to your body.',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right,
            color: AppColors.textTertiary,
          ),
        ],
      ),
    ),
  );
}
