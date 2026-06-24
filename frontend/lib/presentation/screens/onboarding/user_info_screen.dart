import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/network/api_service.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:fit_guard_app/presentation/navigation/curved_bottom_nav.dart';
import 'package:fit_guard_app/presentation/screens/auth/data/auth_repo.dart';
import 'package:fit_guard_app/presentation/screens/auth/view/login_screen.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:flutter/material.dart';

class UserInfoScreen extends StatefulWidget {
  const UserInfoScreen({super.key});

  @override
  State<UserInfoScreen> createState() => _UserInfoScreenState();
}

class _UserInfoScreenState extends State<UserInfoScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _age = TextEditingController(text: '25');
  final _height = TextEditingController(text: '175');
  final _weight = TextEditingController(text: '75');
  final _dislikes = TextEditingController();
  final _health = TextEditingController();
  final _allergies = TextEditingController();
  String _gender = 'Male';
  String _goal = 'Muscle Building';
  String _experience = 'Beginner';
  String _activity = 'Moderate';
  String _diet = 'No restriction';
  int _days = 4;
  int _meals = 3;
  final Set<String> _limitations = {};
  bool _accepted = false;
  bool _loading = false;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _age,
      _height,
      _weight,
      _dislikes,
      _health,
      _allergies,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    if (!_accepted) {
      _error('Accept the fitness guidance disclaimer to continue.');
      return;
    }
    setState(() => _loading = true);
    final payload = <String, dynamic>{
      'name': _name.text.trim(),
      'age': int.parse(_age.text),
      'gender': _gender,
      'heightCm': double.parse(_height.text),
      'weightKg': double.parse(_weight.text),
      'goal': _goal,
      'experienceLevel': _experience,
      'activityLevel': _activity,
      'daysPerWeek': _days,
      'mealsPerDay': _meals,
      'dietaryPreference': _diet,
      'limitations': _limitations.toList(),
      if (_dislikes.text.trim().isNotEmpty)
        'foodDislikes': _dislikes.text.trim(),
      if (_health.text.trim().isNotEmpty)
        'healthConditions': _health.text.trim(),
      if (_allergies.text.trim().isNotEmpty)
        'allergies': _allergies.text.trim(),
      'disclaimerAccepted': true,
    };
    try {
      final value = await ApiService().post(ApiEndpoints.onboarding, payload);
      if (value is ApiError) throw value;
      await PrefHelper.saveUserInfo(payload);
      await PrefHelper.updateIdentity(name: _name.text.trim());
      await PrefHelper.setOnboardingCompleted(true);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Building your personal plan...')),
      );
      await Future<void>.delayed(const Duration(milliseconds: 700));
      _openApp();
    } catch (error) {
      final apiError = error is ApiError ? error : null;
      if (apiError != null && (apiError.statusCode ?? 0) >= 500) {
        final user = await AuthRepo().autoLogin().catchError((_) => null);
        if (user?.onboardingCompleted == true && mounted) {
          await PrefHelper.setOnboardingCompleted(true);
          _openApp();
          return;
        }
        _error(
          'The server could not finish building your plan. Please try again.',
        );
      } else {
        _error(apiError?.message ?? 'Could not save profile.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _error(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  void _openApp() {
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const CurvedBottomNav()),
      (_) => false,
    );
  }

  Future<void> _signOut() async {
    await AuthRepo().logout();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreenDark()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      automaticallyImplyLeading: false,
      title: const Text('Build your profile'),
      actions: [
        IconButton(
          tooltip: 'Sign out',
          onPressed: _loading ? null : _signOut,
          icon: const Icon(Icons.logout_rounded),
        ),
      ],
    ),
    body: Form(
      key: _formKey,
      child: ListView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 116),
        children: [
          const _ProgressHeader(),
          const SizedBox(height: 24),
          _section(
            title: 'Personal information',
            subtitle: 'Used to personalize safe training targets.',
            icon: Icons.person_outline_rounded,
            children: [
              AppTextField(
                controller: _name,
                label: 'Full name',
                hint: 'How should we call you?',
                icon: Icons.badge_outlined,
                textInputAction: TextInputAction.next,
                validator: _required,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _age,
                label: 'Age',
                icon: Icons.cake_outlined,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.next,
                validator: _positiveInt,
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
                textInputAction: TextInputAction.next,
                validator: _positive,
              ),
              const SizedBox(height: 12),
              _dropdown('Gender', _gender, const [
                'Male',
                'Female',
              ], (value) => _gender = value),
            ],
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Fitness goal',
            subtitle: 'This shapes your weekly plan and recommendations.',
            icon: Icons.flag_outlined,
            children: [
              _dropdown('Primary goal', _goal, const [
                'Weight Loss',
                'Muscle Building',
                'Improve Fitness',
                'Maintain',
              ], (value) => _goal = value),
              const SizedBox(height: 12),
              _dropdown('Experience level', _experience, const [
                'Beginner',
                'Intermediate',
                'Advanced',
              ], (value) => _experience = value),
              const SizedBox(height: 12),
              _dropdown('Activity level', _activity, const [
                'Sedentary',
                'Light',
                'Moderate',
                'Active',
                'Very Active',
              ], (value) => _activity = value),
            ],
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Training preferences',
            subtitle: 'Choose a routine that fits your real schedule.',
            icon: Icons.fitness_center_rounded,
            children: [
              _stepper(
                'Training days per week',
                _days,
                1,
                7,
                (value) => _days = value,
              ),
              const SizedBox(height: 12),
              const Text(
                'Movement limitations',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children:
                    [
                          'Knee',
                          'Shoulder',
                          'Lower back',
                          'Wrist',
                          'Elbow',
                          'Hip',
                          'Neck',
                        ]
                        .map(
                          (item) => FilterChip(
                            label: Text(item),
                            selected: _limitations.contains(item),
                            onSelected: (selected) => setState(
                              () => selected
                                  ? _limitations.add(item)
                                  : _limitations.remove(item),
                            ),
                          ),
                        )
                        .toList(),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _section(
            title: 'Nutrition preferences',
            subtitle: 'Help FitGuard shape practical meal guidance.',
            icon: Icons.restaurant_menu_rounded,
            children: [
              _stepper(
                'Meals per day',
                _meals,
                1,
                12,
                (value) => _meals = value,
              ),
              const SizedBox(height: 12),
              _dropdown('Dietary preference', _diet, const [
                'No restriction',
                'Vegetarian',
                'Vegan',
                'Pescatarian',
                'Low-carb',
              ], (value) => _diet = value),
              const SizedBox(height: 12),
              AppTextField(
                controller: _dislikes,
                label: 'Food dislikes (optional)',
                icon: Icons.no_food_outlined,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _health,
                label: 'Health conditions (optional)',
                icon: Icons.medical_information_outlined,
              ),
              const SizedBox(height: 12),
              AppTextField(
                controller: _allergies,
                label: 'Allergies (optional)',
                icon: Icons.health_and_safety_outlined,
              ),
            ],
          ),
          const SizedBox(height: 16),
          AppCard(
            color: AppColors.primarySoft,
            child: CheckboxListTile(
              value: _accepted,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (value) => setState(() => _accepted = value == true),
              title: const Text(
                'I understand that FitGuard gives fitness guidance, not medical advice.',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: AppButton(
          label: 'Build my plan',
          icon: Icons.arrow_forward_rounded,
          loading: _loading,
          onPressed: _submit,
        ),
      ),
    ),
  );

  Widget _section({
    required String title,
    required String subtitle,
    required IconData icon,
    required List<Widget> children,
  }) => AppCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.primarySoft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(icon, color: AppColors.primaryDark),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleMedium),
                  Text(subtitle, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        ...children,
      ],
    ),
  );

  Widget _dropdown(
    String label,
    String value,
    List<String> values,
    ValueChanged<String> changed,
  ) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: values
        .map((item) => DropdownMenuItem(value: item, child: Text(item)))
        .toList(),
    onChanged: (selected) {
      if (selected != null) setState(() => changed(selected));
    },
  );

  Widget _stepper(
    String label,
    int value,
    int min,
    int max,
    ValueChanged<int> changed,
  ) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: AppColors.surfaceMuted,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          tooltip: 'Decrease',
          onPressed: value > min
              ? () => setState(() => changed(value - 1))
              : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        SizedBox(
          width: 28,
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
        ),
        IconButton(
          tooltip: 'Increase',
          onPressed: value < max
              ? () => setState(() => changed(value + 1))
              : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    ),
  );

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required' : null;
  String? _positive(String? value) =>
      (double.tryParse(value ?? '') ?? 0) <= 0 ? 'Enter a valid value' : null;
  String? _positiveInt(String? value) =>
      (int.tryParse(value ?? '') ?? 0) <= 0 ? 'Enter a valid value' : null;
}

class _ProgressHeader extends StatelessWidget {
  const _ProgressHeader();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Text(
            'Almost there',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const Spacer(),
          const Text(
            'Step 2 of 2',
            style: TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      const Text(
        'Tell us what you are working toward. You can update these details later.',
        style: TextStyle(color: AppColors.textSecondary),
      ),
      const SizedBox(height: 14),
      const LinearProgressIndicator(value: 1, minHeight: 6),
    ],
  );
}
