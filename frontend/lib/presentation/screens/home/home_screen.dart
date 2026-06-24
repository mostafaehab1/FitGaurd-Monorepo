import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:fit_guard_app/features/coaches/coach_application_screen.dart';
import 'package:fit_guard_app/features/coaches/coaches_screen.dart';
import 'package:fit_guard_app/features/coach_workspace/coach_workspace_screen.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/features/notifications/notifications_screen.dart';
import 'package:fit_guard_app/features/profile/profile_repository.dart';
import 'package:fit_guard_app/features/progress/screens/progress_dashboard_screen.dart';
import 'package:fit_guard_app/presentation/screens/workouts/exercise_catalog_screen.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/material.dart';

class HomeScreenDark extends StatefulWidget {
  final ValueChanged<int>? onTabChange;

  const HomeScreenDark({super.key, this.onTabChange});

  @override
  State<HomeScreenDark> createState() => _HomeScreenDarkState();
}

class _HomeScreenDarkState extends State<HomeScreenDark> {
  _HomeData? _cached;
  late Future<_HomeData> _future = _load();

  @override
  void initState() {
    super.initState();
    ProfileRepository.revision.addListener(_reload);
  }

  @override
  void dispose() {
    ProfileRepository.revision.removeListener(_reload);
    super.dispose();
  }

  void _reload() {
    if (mounted) {
      setState(() {
        _future = _load();
      });
    }
  }

  Future<_HomeData> _load({bool refreshPlan = false}) async {
    final values = await Future.wait([
      ProfileRepository().getProfile(),
      FitGuardRepository.instance.getMyPlan(refresh: refreshPlan),
      FitGuardRepository.instance.getProgressSummary(),
      FitGuardRepository.instance.getNotifications(unread: true),
      PrefHelper.getUserRole(),
    ]);
    final data = _HomeData(
      profile: values[0] as UserProfile,
      plan: values[1] as PlanAssignment?,
      progress: values[2] as ProgressSummaryData,
      unread: (values[3] as List<NotificationData>).length,
      role: values[4] as String,
    );
    _cached = data;
    return data;
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load(refreshPlan: true);
    });
    try {
      await _future;
    } catch (_) {}
  }

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: FutureBuilder<_HomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              _cached == null) {
            return _HomeLoading(onRetry: _refresh);
          }
          if (snapshot.hasError && _cached == null) {
            return _HomeError(error: snapshot.error, onRetry: _refresh);
          }
          final data = snapshot.data ?? _cached!;
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
              children: [
                _Header(
                  profile: data.profile,
                  unread: data.unread,
                  onNotifications: () => _push(const NotificationsScreen()),
                ),
                const SizedBox(height: 24),
                _TodayPlanCard(
                  plan: data.plan,
                  onOpen: () => widget.onTabChange?.call(1),
                ),
                const SizedBox(height: 24),
                const SectionHeader(
                  title: 'Your progress',
                  subtitle: 'Built from completed FitGuard sessions.',
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 128,
                  child: Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          label: 'Workouts',
                          value: '${data.progress.completedWorkouts}',
                          icon: Icons.fitness_center_rounded,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: StatCard(
                          label: 'Total reps',
                          value: '${data.progress.totalReps}',
                          icon: Icons.repeat_rounded,
                          color: AppColors.secondary,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: StatCard(
                          label: 'Accuracy',
                          value: '${(data.progress.accuracy * 100).round()}%',
                          icon: Icons.track_changes_rounded,
                          color: AppColors.info,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                const SectionHeader(
                  title: 'Explore FitGuard',
                  subtitle: 'Everything you need for the next session.',
                ),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  // Taller cells so the card content fits even at larger system
                  // font scales (1.18 overflowed on real devices).
                  childAspectRatio: 1.02,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  children: [
                    FeatureCard(
                      title: 'Progress',
                      subtitle: 'Trends, risk and history',
                      icon: Icons.insights_rounded,
                      color: AppColors.info,
                      onTap: () => _push(const ProgressDashboardScreen()),
                    ),
                    FeatureCard(
                      title: 'Coaches',
                      subtitle: 'Find expert support',
                      icon: Icons.groups_2_outlined,
                      color: AppColors.secondary,
                      onTap: () => _push(const CoachesScreen()),
                    ),
                    FeatureCard(
                      title: 'Nutrition',
                      subtitle: 'Meals and daily targets',
                      icon: Icons.restaurant_menu_rounded,
                      color: AppColors.success,
                      onTap: () => widget.onTabChange?.call(2),
                    ),
                    FeatureCard(
                      title: 'Exercises',
                      subtitle: 'Tracked and guided moves',
                      icon: Icons.sports_gymnastics_rounded,
                      color: AppColors.warning,
                      onTap: () => _push(const ExerciseCatalogScreen()),
                    ),
                    if (data.role == 'user')
                      FeatureCard(
                        title: 'Become a coach',
                        subtitle: 'Apply to coach athletes',
                        icon: Icons.workspace_premium_outlined,
                        color: AppColors.primaryDark,
                        onTap: () => _push(const CoachApplicationScreen()),
                      ),
                    if (data.role == 'coach')
                      FeatureCard(
                        title: 'Coach workspace',
                        subtitle: 'Athletes, progress and plans',
                        icon: Icons.assignment_ind_outlined,
                        color: AppColors.primaryDark,
                        onTap: () => _push(const CoachWorkspaceScreen()),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

class _HomeData {
  final UserProfile profile;
  final PlanAssignment? plan;
  final ProgressSummaryData progress;
  final int unread;
  final String role;

  const _HomeData({
    required this.profile,
    required this.plan,
    required this.progress,
    required this.unread,
    required this.role,
  });
}

class _Header extends StatelessWidget {
  final UserProfile profile;
  final int unread;
  final VoidCallback onNotifications;

  const _Header({
    required this.profile,
    required this.unread,
    required this.onNotifications,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 48,
        height: 48,
        decoration: BoxDecoration(
          color: AppColors.primarySoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Icon(Icons.person, color: AppColors.primaryDark),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Hi, ${profile.name}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Text(
              profile.goal.isEmpty ? 'Ready to move?' : profile.goal,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      Badge(
        isLabelVisible: unread > 0,
        label: Text('$unread'),
        child: IconButton.filledTonal(
          tooltip: 'Notifications',
          onPressed: onNotifications,
          icon: const Icon(Icons.notifications_none_rounded),
        ),
      ),
    ],
  );
}

class _TodayPlanCard extends StatelessWidget {
  final PlanAssignment? plan;
  final VoidCallback onOpen;

  const _TodayPlanCard({required this.plan, required this.onOpen});

  @override
  Widget build(BuildContext context) {
    final trainingDays =
        plan?.days.where((day) => !day.rest).toList() ?? const [];
    final nextDay = trainingDays.isEmpty ? null : trainingDays.first;
    return AppCard(
      color: AppColors.primarySoft,
      onTap: onOpen,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.calendar_today_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Today's plan",
                      style: TextStyle(
                        color: AppColors.primaryDark,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      plan == null
                          ? 'Generate your active plan'
                          : plan!.source == 'coach'
                          ? 'Assigned by your coach'
                          : 'Personalized by FitGuard',
                      style: const TextStyle(color: AppColors.primaryDark),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_rounded,
                color: AppColors.primaryDark,
              ),
            ],
          ),
          if (plan != null) ...[
            const SizedBox(height: 18),
            Text(
              nextDay == null
                  ? 'Recovery day'
                  : '${nextDay.dayOfWeek} · ${nextDay.focus}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            Text(
              nextDay == null
                  ? 'Use today to recover and prepare.'
                  : '${nextDay.items.length} exercises ready',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _PlanMetric(
                  '${plan!.nutrition.dailyCalories} kcal',
                  Icons.local_fire_department_outlined,
                ),
                _PlanMetric(
                  '${plan!.nutrition.protein}g protein',
                  Icons.egg_alt_outlined,
                ),
                _PlanMetric(
                  '${plan!.nutrition.hydrationLiters}L water',
                  Icons.water_drop_outlined,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanMetric extends StatelessWidget {
  final String label;
  final IconData icon;

  const _PlanMetric(this.label, this.icon);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: AppColors.primaryDark),
        const SizedBox(width: 5),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class _HomeLoading extends StatelessWidget {
  final Future<void> Function() onRetry;
  const _HomeLoading({required this.onRetry});

  @override
  Widget build(BuildContext context) => OfflineAwareLoading(
    onRetry: onRetry,
    skeleton: const DashboardSkeleton(),
  );
}

class _HomeError extends StatelessWidget {
  final Object? error;
  final Future<void> Function() onRetry;

  const _HomeError({required this.error, required this.onRetry});

  @override
  Widget build(BuildContext context) => DataErrorState(
    error: error,
    onRetry: onRetry,
    title: 'Couldn’t load your dashboard',
  );
}
