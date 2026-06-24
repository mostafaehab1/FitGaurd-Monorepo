import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/features/profile/profile_repository.dart';
import 'package:fit_guard_app/presentation/screens/onboarding/user_info_screen.dart';
import 'package:fit_guard_app/presentation/screens/workouts/exercise_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:fit_guard_app/shared/loading_states.dart';

class WorkoutPlanScreen extends StatefulWidget {
  const WorkoutPlanScreen({super.key});
  @override
  State<WorkoutPlanScreen> createState() => _WorkoutPlanScreenState();
}

class _WorkoutPlanScreenState extends State<WorkoutPlanScreen> {
  PlanAssignment? _cached;
  bool _hasLoaded = false;
  late Future<PlanAssignment?> _future = _load();
  bool _generating = false;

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
      _future = _load();
    });
  }

  Future<PlanAssignment?> _load({bool refresh = false}) async {
    if (!await PrefHelper.hasCompletedOnboarding()) {
      _hasLoaded = true;
      return null;
    }
    final plan = await FitGuardRepository.instance.getMyPlan(refresh: refresh);
    _cached = plan;
    _hasLoaded = true;
    return plan;
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load(refresh: true);
    });
    try {
      await _future;
    } catch (_) {}
  }

  Future<void> _generate() async {
    setState(() => _generating = true);
    try {
      final plan = await FitGuardRepository.instance.generateAiPlan();
      if (mounted) {
        _cached = plan;
        _hasLoaded = true;
        setState(() {
          _future = Future.value(plan);
        });
      }
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isOfflineError(error)
              ? 'No internet connection. Check your connection and try again.'
              : 'Couldn’t update your workout plan. Please try again.',
        ),
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      title: const Text('Workout Plan'),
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
          return _ErrorState(error: snapshot.error!, retry: _refresh);
        }
        final plan = snapshot.data ?? _cached;
        if (plan == null) {
          return _NoPlan(generating: _generating, generate: _generate);
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  gradient: AppColors.primaryGradient,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.source == 'coach' ? 'COACH PLAN' : 'AI PLAN',
                      style: const TextStyle(color: Colors.white70),
                    ),
                    Text(
                      '${plan.days.where((day) => !day.rest).length} training days',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    if (plan.notes.isNotEmpty) Text(plan.notes),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              if (plan.days.isEmpty)
                const Text(
                  'The active plan has no workout days.',
                  style: TextStyle(color: AppColors.textSecondary),
                )
              else
                ...plan.days.map(
                  (day) => Card(
                    color: AppColors.cardBackground,
                    child: ListTile(
                      onTap: day.rest
                          ? null
                          : () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) =>
                                    ExerciseListScreen(plan: plan, day: day),
                              ),
                            ),
                      leading: Icon(
                        day.rest ? Icons.bedtime : Icons.fitness_center,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        '${day.dayOfWeek} - ${day.focus}',
                        style: const TextStyle(
                          color: AppColors.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        day.rest
                            ? 'Recovery day'
                            : '${day.items.length} exercises',
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _NoPlan extends StatelessWidget {
  final bool generating;
  final VoidCallback generate;
  const _NoPlan({required this.generating, required this.generate});
  @override
  Widget build(BuildContext context) => FutureBuilder<bool>(
    future: PrefHelper.hasCompletedOnboarding(),
    builder: (context, snapshot) {
      final completed = snapshot.data == true;
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.assignment_outlined, size: 52),
              const SizedBox(height: 12),
              Text(completed ? 'No active plan' : 'Complete onboarding first'),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: generating
                    ? null
                    : completed
                    ? generate
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const UserInfoScreen(),
                        ),
                      ),
                child: generating
                    ? const CircularProgressIndicator()
                    : Text(
                        completed ? 'Generate My AI Plan' : 'Finish Onboarding',
                      ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

class _ErrorState extends StatelessWidget {
  final Object error;
  final Future<void> Function() retry;
  const _ErrorState({required this.error, required this.retry});
  @override
  Widget build(BuildContext context) => DataErrorState(
    error: error,
    onRetry: retry,
    title: 'Couldn’t load your workout plan',
  );
}
