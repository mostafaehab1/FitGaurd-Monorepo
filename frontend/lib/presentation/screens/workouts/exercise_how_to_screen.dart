import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/features/progress/widgets/how_to_content.dart';
import 'package:fit_guard_app/features/progress/widgets/muscle_map.dart';
import 'package:flutter/material.dart';

/// Standalone How-to page (used from the exercise catalog).
class ExerciseHowToScreen extends StatelessWidget {
  final ExerciseCatalogItem exercise;
  const ExerciseHowToScreen({super.key, required this.exercise});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: Text(exercise.name)),
    body: ExerciseHowToView(exercise: exercise),
  );
}

/// Reusable How-to content: demo GIF + numbered steps + muscles worked + tips.
/// Rendered both standalone and inside the workout screen's "How to" toggle.
class ExerciseHowToView extends StatelessWidget {
  final ExerciseCatalogItem exercise;
  const ExerciseHowToView({super.key, required this.exercise});

  @override
  Widget build(BuildContext context) {
    final content = howToFor(
      trackedKey: exercise.trackedKey,
      name: exercise.name,
    );
    if (content == null) return _fallback(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        _DemoCard(content: content),
        const SizedBox(height: 16),
        const _SectionTitle(
          icon: Icons.format_list_numbered_rounded,
          title: 'How to do it',
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < content.steps.length; i++)
          _StepRow(number: i + 1, text: content.steps[i]),
        const SizedBox(height: 20),
        const _SectionTitle(
          icon: Icons.accessibility_new_rounded,
          title: 'Muscles worked',
        ),
        const SizedBox(height: 10),
        _MusclesWorked(highlight: content.muscleHighlight),
        if (content.tips.isNotEmpty) ...[
          const SizedBox(height: 20),
          const _SectionTitle(
            icon: Icons.error_outline_rounded,
            title: 'Avoid these mistakes',
            color: AppColors.warning,
          ),
          const SizedBox(height: 10),
          for (final t in content.tips) _TipRow(text: t),
        ],
      ],
    );
  }

  Widget _fallback(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const _SectionTitle(
              icon: Icons.info_outline_rounded,
              title: 'Instructions',
            ),
            const SizedBox(height: 10),
            Text(
              exercise.instructions.isEmpty
                  ? 'No instructions available for this exercise yet.'
                  : exercise.instructions,
              style: const TextStyle(height: 1.5),
            ),
          ],
        ),
      ),
    ],
  );
}

class _DemoCard extends StatelessWidget {
  final HowToContent content;
  const _DemoCard({required this.content});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: content.hasGif
            ? Image.asset(
                content.gifAsset,
                height: 250,
                width: double.infinity,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                errorBuilder: (_, __, ___) => _placeholder(),
              )
            : _placeholder(),
      ),
      if (content.source.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Demo by ${content.source}',
            style: const TextStyle(
              color: AppColors.textTertiary,
              fontSize: 11,
            ),
          ),
        ),
    ],
  );

  Widget _placeholder() => SizedBox(
    height: 200,
    width: double.infinity,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: const [
        Icon(Icons.timer_outlined, size: 40, color: AppColors.textTertiary),
        SizedBox(height: 8),
        Text(
          'Isometric hold — follow the steps below',
          style: TextStyle(color: AppColors.textTertiary),
        ),
      ],
    ),
  );
}

class _SectionTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color? color;
  const _SectionTitle({required this.icon, required this.title, this.color});
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: color ?? AppColors.primary),
      const SizedBox(width: 8),
      Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    ],
  );
}

class _StepRow extends StatelessWidget {
  final int number;
  final String text;
  const _StepRow({required this.number, required this.text});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.primarySoft,
            borderRadius: BorderRadius.circular(7),
          ),
          child: Text(
            '$number',
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(text, style: const TextStyle(height: 1.4, fontSize: 14)),
          ),
        ),
      ],
    ),
  );
}

class _TipRow extends StatelessWidget {
  final String text;
  const _TipRow({required this.text});
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.close_rounded, size: 16, color: AppColors.error),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ),
      ],
    ),
  );
}

class _MusclesWorked extends StatelessWidget {
  final Map<String, String> highlight;
  const _MusclesWorked({required this.highlight});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.borderLight),
    ),
    child: Column(
      children: [
        SizedBox(
          height: 230,
          child: Row(
            children: [
              Expanded(child: MuscleMap(front: true, highlight: highlight)),
              const SizedBox(width: 8),
              Expanded(child: MuscleMap(front: false, highlight: highlight)),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 16,
          runSpacing: 6,
          alignment: WrapAlignment.center,
          children: const [
            _Key(color: Color(0xFFEF4444), label: 'Primary'),
            _Key(color: Color(0xFFF59E0B), label: 'Secondary'),
            _Key(color: Color(0xFFC4CDDA), label: 'Not targeted'),
          ],
        ),
      ],
    ),
  );
}

class _Key extends StatelessWidget {
  final Color color;
  final String label;
  const _Key({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 6),
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
    ],
  );
}
