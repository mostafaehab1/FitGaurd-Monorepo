import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/features/coach_workspace/coach_workspace_repository.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/shared/app_ui.dart';
import 'package:flutter/material.dart';

class CoachPlanEditorScreen extends StatefulWidget {
  final String userId;
  final String subscriberName;

  const CoachPlanEditorScreen({
    super.key,
    required this.userId,
    required this.subscriberName,
  });

  @override
  State<CoachPlanEditorScreen> createState() => _CoachPlanEditorScreenState();
}

class _CoachPlanEditorScreenState extends State<CoachPlanEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _focus = TextEditingController(text: 'Full body');
  final _calories = TextEditingController(text: '2200');
  final _protein = TextEditingController(text: '150');
  final _carbs = TextEditingController(text: '240');
  final _fat = TextEditingController(text: '70');
  final _notes = TextEditingController();
  final List<_PlanDraftExercise> _items = [];
  String _day = 'Mon';
  bool _saving = false;

  @override
  void dispose() {
    _focus.dispose();
    _calories.dispose();
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _addExercise() async {
    final catalog = await FitGuardRepository.instance.getExercises();
    if (!mounted) return;
    final draft = await showModalBottomSheet<_PlanDraftExercise>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _ExerciseDraftSheet(catalog: catalog),
    );
    if (draft != null && mounted) setState(() => _items.add(draft));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_items.isEmpty) {
      _message('Add at least one exercise.', AppColors.error);
      return;
    }
    setState(() => _saving = true);
    try {
      await CoachWorkspaceRepository.instance.assignPlan({
        'userId': widget.userId,
        'workout': {
          'weeklySchedule': [
            {
              'dayOfWeek': _day,
              'focus': _focus.text.trim(),
              'rest': false,
              'items': _items.map((item) => item.toJson()).toList(),
            },
          ],
          'notes': _notes.text.trim(),
        },
        'nutrition': {
          'dailyCalories': int.parse(_calories.text),
          'protein_g': int.parse(_protein.text),
          'carbs_g': int.parse(_carbs.text),
          'fat_g': int.parse(_fat.text),
          'mealStructure': const [],
        },
        'notes': _notes.text.trim(),
      });
      if (!mounted) return;
      _message('Coach plan assigned.', AppColors.success);
      Navigator.pop(context, true);
    } catch (error) {
      _message(
        error is ApiError ? error.message : 'Could not assign plan.',
        AppColors.error,
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String text, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text), backgroundColor: color));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text('Plan for ${widget.subscriberName}')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const SectionHeader(
            title: 'Workout schedule',
            subtitle: 'Create a starting day with backend catalog exercises.',
          ),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  initialValue: _day,
                  decoration: const InputDecoration(labelText: 'Day'),
                  items: const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun']
                      .map(
                        (day) => DropdownMenuItem(value: day, child: Text(day)),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) setState(() => _day = value);
                  },
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _focus,
                  label: 'Day focus',
                  validator: _required,
                ),
                const SizedBox(height: 12),
                ..._items.asMap().entries.map(
                  (entry) => ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(entry.value.name),
                    subtitle: Text(
                      '${entry.value.sets} sets · ${entry.value.reps} · ${entry.value.intensity}',
                    ),
                    trailing: IconButton(
                      onPressed: () =>
                          setState(() => _items.removeAt(entry.key)),
                      icon: const Icon(Icons.delete_outline),
                    ),
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _addExercise,
                  icon: const Icon(Icons.add),
                  label: const Text('Add exercise'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeader(title: 'Nutrition targets'),
          const SizedBox(height: 12),
          AppCard(
            child: Column(
              children: [
                AppTextField(
                  controller: _calories,
                  label: 'Daily calories',
                  keyboardType: TextInputType.number,
                  validator: _positiveInt,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _protein,
                  label: 'Protein (g)',
                  keyboardType: TextInputType.number,
                  validator: _positiveInt,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _carbs,
                  label: 'Carbs (g)',
                  keyboardType: TextInputType.number,
                  validator: _positiveInt,
                ),
                const SizedBox(height: 12),
                AppTextField(
                  controller: _fat,
                  label: 'Fat (g)',
                  keyboardType: TextInputType.number,
                  validator: _positiveInt,
                ),
                const SizedBox(height: 12),
                AppTextField(controller: _notes, label: 'Plan notes'),
              ],
            ),
          ),
          const SizedBox(height: 20),
          AppButton(
            label: 'Assign coach plan',
            loading: _saving,
            onPressed: _save,
          ),
        ],
      ),
    ),
  );

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'Required' : null;
  String? _positiveInt(String? value) =>
      (int.tryParse(value ?? '') ?? 0) <= 0 ? 'Enter a valid number' : null;
}

class _PlanDraftExercise {
  final String trackedKey;
  final String name;
  final int sets;
  final String reps;
  final int restSeconds;
  final String intensity;

  const _PlanDraftExercise({
    required this.trackedKey,
    required this.name,
    required this.sets,
    required this.reps,
    required this.restSeconds,
    required this.intensity,
  });

  Map<String, dynamic> toJson() => {
    'trackedKey': trackedKey,
    'sets': sets,
    'reps': reps,
    'restSeconds': restSeconds,
    'intensity': intensity,
  };
}

class _ExerciseDraftSheet extends StatefulWidget {
  final List<ExerciseCatalogItem> catalog;

  const _ExerciseDraftSheet({required this.catalog});

  @override
  State<_ExerciseDraftSheet> createState() => _ExerciseDraftSheetState();
}

class _ExerciseDraftSheetState extends State<_ExerciseDraftSheet> {
  final _sets = TextEditingController(text: '3');
  final _reps = TextEditingController(text: '8-12');
  final _rest = TextEditingController(text: '90');
  final _intensity = TextEditingController(text: 'RPE 7');
  ExerciseCatalogItem? _selected;

  @override
  void dispose() {
    _sets.dispose();
    _reps.dispose();
    _rest.dispose();
    _intensity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.fromLTRB(
      20,
      4,
      20,
      MediaQuery.viewInsetsOf(context).bottom + 20,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Add exercise', style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        DropdownButtonFormField<ExerciseCatalogItem>(
          initialValue: _selected,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Exercise'),
          items: widget.catalog
              .where((item) => item.trackedKey.isNotEmpty)
              .map(
                (item) => DropdownMenuItem(value: item, child: Text(item.name)),
              )
              .toList(),
          onChanged: (value) => setState(() => _selected = value),
        ),
        const SizedBox(height: 12),
        AppTextField(
          controller: _sets,
          label: 'Sets',
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        AppTextField(controller: _reps, label: 'Reps'),
        const SizedBox(height: 12),
        AppTextField(
          controller: _rest,
          label: 'Rest seconds',
          keyboardType: TextInputType.number,
        ),
        const SizedBox(height: 12),
        AppTextField(controller: _intensity, label: 'Intensity'),
        const SizedBox(height: 18),
        AppButton(
          label: 'Add to plan',
          onPressed: () {
            final exercise = _selected;
            final sets = int.tryParse(_sets.text) ?? 0;
            final rest = int.tryParse(_rest.text) ?? 0;
            if (exercise == null || sets <= 0 || rest < 0) return;
            Navigator.pop(
              context,
              _PlanDraftExercise(
                trackedKey: exercise.trackedKey,
                name: exercise.name,
                sets: sets,
                reps: _reps.text.trim(),
                restSeconds: rest,
                intensity: _intensity.text.trim(),
              ),
            );
          },
        ),
      ],
    ),
  );
}
