import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/presentation/screens/workouts/exercise_detail_screen.dart';
import 'package:fit_guard_app/presentation/screens/workouts/tracked_workout_screen.dart';
import 'package:flutter/material.dart';
import 'package:fit_guard_app/shared/loading_states.dart';

class ExerciseListScreen extends StatefulWidget {
  final PlanAssignment plan;
  final WorkoutDayPlan day;
  const ExerciseListScreen({super.key, required this.plan, required this.day});
  @override
  State<ExerciseListScreen> createState() => _ExerciseListScreenState();
}

class _ExerciseListScreenState extends State<ExerciseListScreen> {
  List<ExerciseCatalogItem> _cached = const [];
  bool _hasCache = false;
  late Future<List<ExerciseCatalogItem>> _future = _load();

  Future<List<ExerciseCatalogItem>> _load() async {
    final items = await FitGuardRepository.instance.getExercises();
    _cached = items;
    _hasCache = true;
    return items;
  }

  Future<void> _retry() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      title: Text(widget.day.focus),
    ),
    body: FutureBuilder<List<ExerciseCatalogItem>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !_hasCache) {
          return OfflineAwareLoading(
            onRetry: _retry,
            skeleton: const ListSkeleton(),
          );
        }
        if (snapshot.hasError && !_hasCache) {
          return DataErrorState(error: snapshot.error, onRetry: _retry);
        }
        final catalog = {
          for (final exercise in snapshot.data ?? _cached)
            exercise.trackedKey: exercise,
        };
        final exercises = snapshot.data ?? _cached;
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: widget.day.items.length + 1,
          itemBuilder: (context, index) {
            if (index == 0) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: FilledButton.icon(
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TrackedWorkoutScreen(
                        day: widget.day,
                        exercises: exercises,
                      ),
                    ),
                  ),
                  icon: const Icon(Icons.videocam),
                  label: const Text('Start Tracked Workout'),
                ),
              );
            }
            index--;
            final item = widget.day.items[index];
            final exercise = catalog[item.trackedKey];
            return TweenAnimationBuilder<double>(
              duration: Duration(milliseconds: 250 + index * 80),
              tween: Tween(begin: 0, end: 1),
              builder: (context, value, child) => Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(0, 14 * (1 - value)),
                  child: child,
                ),
              ),
              child: Card(
                color: AppColors.cardBackground,
                child: ListTile(
                  onTap: exercise == null
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ExerciseDetailScreen(
                              exercise: exercise,
                              planItem: item,
                              dayFocus: widget.day.focus,
                            ),
                          ),
                        ),
                  leading: Icon(
                    exercise?.isTracked == true
                        ? Icons.videocam_outlined
                        : Icons.play_circle_outline,
                    color: exercise == null
                        ? AppColors.error
                        : AppColors.primary,
                  ),
                  title: Text(
                    item.exerciseName,
                    style: const TextStyle(color: AppColors.textPrimary),
                  ),
                  subtitle: Text(
                    exercise == null
                        ? 'Unavailable in the exercise catalog'
                        : '${item.sets} sets x ${item.reps} - ${exercise.type}',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
              ),
            );
          },
        );
      },
    ),
  );
}
