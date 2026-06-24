import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/profile/profile_repository.dart';
import 'package:fit_guard_app/features/progress/screens/history_screen.dart';
import 'package:fit_guard_app/features/progress/screens/progress_dashboard_screen.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/material.dart';

class ProfileScreen extends StatefulWidget {
  final ValueChanged<int>? onTabChange;

  const ProfileScreen({super.key, this.onTabChange});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserProfile? _cached;
  late Future<UserProfile> _future = _loadProfile();

  Future<UserProfile> _loadProfile() async {
    final profile = await ProfileRepository().getProfile();
    _cached = profile;
    return profile;
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _loadProfile();
    });
    try {
      await _future;
    } catch (_) {}
  }

  Future<void> _edit(UserProfile profile) async {
    final result = await showModalBottomSheet<_ProfileEditResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _EditSheet(profile: profile),
    );
    if (result == null || !mounted) return;
    _cached = result.profile;
    setState(() {
      _future = Future.value(result.profile);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.warning ? AppColors.warning : null,
      ),
    );
  }

  void _push(Widget page) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => page));

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Profile')),
    body: FutureBuilder<UserProfile>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            _cached == null) {
          return OfflineAwareLoading(
            onRetry: _refresh,
            skeleton: const ProfileSkeleton(),
          );
        }
        if (snapshot.hasError && _cached == null) {
          return DataErrorState(
            error: snapshot.error,
            onRetry: _refresh,
            title: 'Couldn’t load your profile',
          );
        }
        final profile = snapshot.data ?? _cached!;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
            children: [
              _ProfileHeader(profile: profile, onEdit: () => _edit(profile)),
              const SizedBox(height: 20),
              const SectionHeader(
                title: 'Your details',
                subtitle: 'Used to personalize plans and recommendations.',
              ),
              const SizedBox(height: 12),
              AppCard(
                child: Column(
                  children: [
                    ProfileInfoRow(
                      label: 'Age',
                      value: profile.age?.toString() ?? 'Not set',
                      icon: Icons.cake_outlined,
                    ),
                    const Divider(height: 1),
                    ProfileInfoRow(
                      label: 'Height',
                      value: profile.heightCm == null
                          ? 'Not set'
                          : '${profile.heightCm} cm',
                      icon: Icons.height_rounded,
                    ),
                    const Divider(height: 1),
                    ProfileInfoRow(
                      label: 'Weight',
                      value: profile.weightKg == null
                          ? 'Not set'
                          : '${profile.weightKg} kg',
                      icon: Icons.monitor_weight_outlined,
                    ),
                    const Divider(height: 1),
                    ProfileInfoRow(
                      label: 'Experience',
                      value: _display(profile.experienceLevel),
                      icon: Icons.trending_up_rounded,
                    ),
                    const Divider(height: 1),
                    ProfileInfoRow(
                      label: 'Activity',
                      value: _display(profile.activityLevel),
                      icon: Icons.directions_run_rounded,
                    ),
                    const Divider(height: 1),
                    ProfileInfoRow(
                      label: 'Training days',
                      value: profile.daysPerWeek == null
                          ? 'Not set'
                          : '${profile.daysPerWeek} per week',
                      icon: Icons.calendar_month_outlined,
                    ),
                    const Divider(height: 1),
                    ProfileInfoRow(
                      label: 'Meals',
                      value: profile.mealsPerDay == null
                          ? 'Not set'
                          : '${profile.mealsPerDay} per day',
                      icon: Icons.restaurant_outlined,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const SectionHeader(title: 'Account & activity'),
              const SizedBox(height: 12),
              AppCard(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    _MenuRow(
                      title: 'Progress dashboard',
                      subtitle: 'Accuracy, risk and trends',
                      icon: Icons.insights_rounded,
                      onTap: () => _push(const ProgressDashboardScreen()),
                    ),
                    const Divider(height: 1),
                    _MenuRow(
                      title: 'Workout history',
                      subtitle: 'Review completed sessions',
                      icon: Icons.history_rounded,
                      onTap: () => _push(const HistoryScreen()),
                    ),
                    const Divider(height: 1),
                    _MenuRow(
                      title: 'Nutrition preferences',
                      subtitle: 'View your active nutrition plan',
                      icon: Icons.restaurant_menu_rounded,
                      onTap: () => widget.onTabChange?.call(2),
                    ),
                    const Divider(height: 1),
                    _MenuRow(
                      title: 'Settings',
                      subtitle: 'Notifications, units and privacy',
                      icon: Icons.settings_outlined,
                      onTap: () => widget.onTabChange?.call(3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );

  String _display(String value) => value.trim().isEmpty ? 'Not set' : value;
}

class _ProfileHeader extends StatelessWidget {
  final UserProfile profile;
  final VoidCallback onEdit;

  const _ProfileHeader({required this.profile, required this.onEdit});

  @override
  Widget build(BuildContext context) => AppCard(
    color: AppColors.primarySoft,
    child: Row(
      children: [
        Container(
          width: 60,
          height: 60,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Icon(Icons.person, color: Colors.white, size: 32),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                profile.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 3),
              Text(
                profile.goal.isEmpty ? 'Goal not set' : profile.goal,
                style: const TextStyle(color: AppColors.primaryDark),
              ),
            ],
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'Edit profile',
          onPressed: onEdit,
          icon: const Icon(Icons.edit_outlined),
        ),
      ],
    ),
  );
}

class _MenuRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _MenuRow({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
    leading: Icon(icon, color: AppColors.primary),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(subtitle),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: onTap,
  );
}

class _EditSheet extends StatefulWidget {
  final UserProfile profile;

  const _EditSheet({required this.profile});

  @override
  State<_EditSheet> createState() => _EditSheetState();
}

class _EditSheetState extends State<_EditSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.profile.name);
  late final _height = TextEditingController(
    text: widget.profile.heightCm?.toString(),
  );
  late final _weight = TextEditingController(
    text: widget.profile.weightKg?.toString(),
  );
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _height.dispose();
    _weight.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);
    try {
      final saved = await ProfileRepository().updateProfile(
        widget.profile.copyWith(
          name: _name.text.trim(),
          heightCm: double.parse(_height.text),
          weightKg: double.parse(_weight.text),
        ),
        notifyListeners: false,
      );
      var message = 'Profile and nutrition targets updated.';
      var warning = false;
      try {
        final currentPlan = await FitGuardRepository.instance.getMyPlan(
          refresh: true,
        );
        if (currentPlan?.source == 'coach') {
          message = 'Profile updated. Your active coach plan was kept.';
        } else {
          await FitGuardRepository.instance.generateAiPlan();
        }
      } catch (error) {
        warning = true;
        message = isOfflineError(error)
            ? 'Profile saved. Your plan will refresh when you are back online.'
            : 'Profile saved, but the nutrition plan could not refresh yet.';
      } finally {
        ProfileRepository.notifyChanged();
      }
      if (mounted) {
        Navigator.pop(
          context,
          _ProfileEditResult(
            profile: saved,
            message: message,
            warning: warning,
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isOfflineError(error)
                  ? 'No internet connection. Your changes were not sent.'
                  : 'Couldn’t save your profile changes. Please try again.',
            ),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    padding: EdgeInsets.fromLTRB(
      20,
      4,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 20,
    ),
    child: Form(
      key: _formKey,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Edit profile', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'These updates sync across your dashboard and plans.',
            style: TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          AppTextField(
            controller: _name,
            label: 'Name',
            icon: Icons.person_outline,
            textInputAction: TextInputAction.next,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Enter your name'
                : null,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _height,
            label: 'Height (cm)',
            icon: Icons.height_rounded,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.next,
            validator: _positive,
          ),
          const SizedBox(height: 12),
          AppTextField(
            controller: _weight,
            label: 'Weight (kg)',
            icon: Icons.monitor_weight_outlined,
            keyboardType: TextInputType.number,
            textInputAction: TextInputAction.done,
            onSubmitted: _loading ? null : _save,
            validator: _positive,
          ),
          const SizedBox(height: 20),
          AppButton(
            label: 'Save changes',
            icon: Icons.check_rounded,
            loading: _loading,
            onPressed: _save,
          ),
        ],
      ),
    ),
  );

  String? _positive(String? value) =>
      (double.tryParse(value ?? '') ?? 0) <= 0 ? 'Enter a valid value' : null;
}

class _ProfileEditResult {
  final UserProfile profile;
  final String message;
  final bool warning;

  const _ProfileEditResult({
    required this.profile,
    required this.message,
    required this.warning,
  });
}
