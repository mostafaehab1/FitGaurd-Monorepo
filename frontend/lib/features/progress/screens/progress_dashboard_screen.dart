import 'dart:math' as math;

import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/features/progress/screens/history_screen.dart';
import 'package:fit_guard_app/features/progress/widgets/body_map.dart';
import 'package:flutter/material.dart';
import 'package:fit_guard_app/shared/loading_states.dart';

class ProgressDashboardScreen extends StatefulWidget {
  const ProgressDashboardScreen({super.key});
  @override
  State<ProgressDashboardScreen> createState() =>
      _ProgressDashboardScreenState();
}

class _ProgressDashboardScreenState extends State<ProgressDashboardScreen> {
  List<dynamic>? _cached;
  late Future<List<dynamic>> _future = _load();

  Future<List<dynamic>> _load() async {
    final data = await Future.wait([
      FitGuardRepository.instance.getProgressSummary(),
      FitGuardRepository.instance.getRisk(),
      FitGuardRepository.instance.getTrends('accuracy'),
      FitGuardRepository.instance.getTrends('risk'),
    ]);
    _cached = data;
    return data;
  }

  Future<void> _refresh() async {
    setState(() => _future = _load());
    try {
      await _future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      title: const Text('Progress'),
      actions: [
        IconButton(
          onPressed: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const HistoryScreen()),
          ),
          icon: const Icon(Icons.history),
          tooltip: 'Workout history',
        ),
      ],
    ),
    body: FutureBuilder<List<dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            _cached == null) {
          return OfflineAwareLoading(
            onRetry: _refresh,
            skeleton: const DashboardSkeleton(),
          );
        }
        if (snapshot.hasError && _cached == null) {
          return DataErrorState(error: snapshot.error, onRetry: _refresh);
        }
        final values = snapshot.data ?? _cached!;
        final summary = values[0] as ProgressSummaryData;
        final risk = values[1] as RiskProfileData;
        final accuracy = values[2] as List<TrendPoint>;
        final riskTrend = values[3] as List<TrendPoint>;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
            children: [
              _StatsRow(summary: summary),
              const SizedBox(height: 16),
              _AccuracyCard(points: accuracy, accuracy: summary.accuracy),
              const SizedBox(height: 12),
              _RiskOverviewCard(risk: risk, riskTrend: riskTrend),
              if (!risk.insufficientData) ...[
                const SizedBox(height: 12),
                _BodyMapCard(risk: risk),
                if (risk.regions.any((r) =>
                    r.band == 'elevated' || r.band == 'high')) ...[
                  const SizedBox(height: 12),
                  _ActionCard(risk: risk),
                ],
                if (risk.exercises.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _ExerciseBreakdownCard(exercises: risk.exercises),
                ],
              ],
              if (summary.topMistakes.isNotEmpty) ...[
                const SizedBox(height: 12),
                _TopMistakesCard(mistakes: summary.topMistakes),
              ],
            ],
          ),
        );
      },
    ),
  );
}

// ──────────────────────────────────────────────────────────────────────────────
// Stats row
// ──────────────────────────────────────────────────────────────────────────────
class _StatsRow extends StatelessWidget {
  final ProgressSummaryData summary;
  const _StatsRow({required this.summary});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _StatChip(
        icon: Icons.fitness_center,
        value: '${summary.completedWorkouts}',
        label: 'Workouts',
        color: AppColors.primary,
      ),
      const SizedBox(width: 8),
      _StatChip(
        icon: Icons.repeat,
        value: summary.totalReps > 999
            ? '${(summary.totalReps / 1000).toStringAsFixed(1)}k'
            : '${summary.totalReps}',
        label: 'Total reps',
        color: AppColors.info,
      ),
      const SizedBox(width: 8),
      _StatChip(
        icon: Icons.check_circle_outline,
        value: '${(summary.accuracy * 100).round()}%',
        label: 'Accuracy',
        color: summary.accuracy >= 0.8
            ? AppColors.success
            : summary.accuracy >= 0.6
            ? AppColors.warning
            : AppColors.error,
      ),
    ],
  );
}

class _StatChip extends StatelessWidget {
  final IconData icon;
  final String value;
  final String label;
  final Color color;
  const _StatChip({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: AppColors.cardBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}

// ──────────────────────────────────────────────────────────────────────────────
// Accuracy card
// ──────────────────────────────────────────────────────────────────────────────
class _AccuracyCard extends StatelessWidget {
  final List<TrendPoint> points;
  final double accuracy;
  const _AccuracyCard({required this.points, required this.accuracy});

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Text(
              'Form accuracy',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
            ),
            const Spacer(),
            Text(
              '${(accuracy * 100).round()}%',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: accuracy >= 0.8 ? AppColors.success : AppColors.warning,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 100,
          child: points.isEmpty
              ? const Center(
                  child: Text(
                    'Complete a tracked workout to start',
                    style: TextStyle(color: AppColors.textTertiary),
                  ),
                )
              : CustomPaint(
                  size: Size.infinite,
                  painter: _AreaChartPainter(
                    points.map((p) => p.value).toList(),
                    AppColors.success,
                  ),
                ),
        ),
      ],
    ),
  );
}

// ──────────────────────────────────────────────────────────────────────────────
// Risk overview card (overall score + mini trend)
// ──────────────────────────────────────────────────────────────────────────────
class _RiskOverviewCard extends StatelessWidget {
  final RiskProfileData risk;
  final List<TrendPoint> riskTrend;
  const _RiskOverviewCard({required this.risk, required this.riskTrend});

  @override
  Widget build(BuildContext context) {
    if (risk.insufficientData) {
      final remaining = risk.minSessions - risk.sessionsConsidered;
      return _Card(
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shield_outlined,
                color: AppColors.info,
                size: 22,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Injury risk profile',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '$remaining more tracked session${remaining == 1 ? '' : 's'} to unlock',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final color = bandColor(risk.overallBand);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Injury risk',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.shield_outlined, color: color, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      '${risk.overallBand[0].toUpperCase()}${risk.overallBand.substring(1)}',
                      style: TextStyle(
                        color: color,
                        fontWeight: FontWeight.bold,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(width: 3),
                    Icon(trendIcon(risk.overallTrend), color: color, size: 12),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 80,
            child: riskTrend.isEmpty
                ? const Center(
                    child: Text(
                      'Building trend data...',
                      style: TextStyle(color: AppColors.textTertiary),
                    ),
                  )
                : CustomPaint(
                    size: Size.infinite,
                    painter: _AreaChartPainter(
                      riskTrend.map((p) => p.value).toList(),
                      color,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Body map card
// ──────────────────────────────────────────────────────────────────────────────
class _BodyMapCard extends StatelessWidget {
  final RiskProfileData risk;
  const _BodyMapCard({required this.risk});

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Risk by body region',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
        ),
        const SizedBox(height: 8),
        BodyMapWidget(regions: risk.regions),
      ],
    ),
  );
}

// ──────────────────────────────────────────────────────────────────────────────
// Actionable insight cards — this is the part that makes it NOT useless
// ──────────────────────────────────────────────────────────────────────────────
const _cueMap = <String, String>{
  'Shoulder': 'Add 5 min of shoulder mobility (band pull-aparts, arm circles) before pressing movements.',
  'Elbow': 'Slow down curling movements. Focus on pinning elbows to your sides and controlling the descent.',
  'Lower back': 'Prioritize core bracing: practice dead bugs and bird dogs before hinge/squat days.',
  'Knee': 'Warm up with bodyweight squats to a box. Focus on pushing knees out over toes.',
};

const _exerciseLabels = <String, String>{
  'bicep_curl': 'Bicep Curl',
  'hammer_curl': 'Hammer Curl',
  'deadlift': 'Deadlift',
  'kettlebell_swing': 'KB Swing',
  'bodyweight_squat': 'Squat',
  'leg_press_machine': 'Leg Press',
  'lunge': 'Lunge',
  'pushup': 'Push-Up',
  'chest_press_machine': 'Chest Press',
  'lat_pulldown': 'Lat Pulldown',
  'seated_row': 'Seated Row',
  'plank': 'Plank',
  'wall_sit': 'Wall Sit',
};

const _mistakeLabels = <String, String>{
  'elbow_drift': 'Elbow drift',
  'back_rounding': 'Back rounding',
  'knee_valgus': 'Knee caving',
  'back_lean': 'Forward lean',
  'insufficient_depth': 'Shallow reps',
  'front_knee_lean': 'Knee over toes',
  'hip_sag': 'Hip sag',
  'incomplete_press': 'Incomplete press',
  'excessive_lean': 'Torso swing',
  'body_line_deviation': 'Body line break',
};

class _ActionCard extends StatelessWidget {
  final RiskProfileData risk;
  const _ActionCard({required this.risk});

  @override
  Widget build(BuildContext context) {
    final hot = risk.regions
        .where((r) => r.band == 'elevated' || r.band == 'high')
        .toList();
    if (hot.isEmpty) return const SizedBox.shrink();

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, color: AppColors.warning, size: 18),
              const SizedBox(width: 8),
              const Text(
                'What to do about it',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final r in hot)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    margin: const EdgeInsets.only(top: 6, right: 10),
                    decoration: BoxDecoration(
                      color: bandColor(r.band),
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          r.region,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: bandColor(r.band),
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _cueMap[r.region] ?? 'Focus on controlled movement with lighter weight.',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Exercise breakdown — which exercises cause the most trouble
// ──────────────────────────────────────────────────────────────────────────────
class _ExerciseBreakdownCard extends StatelessWidget {
  final List<ExerciseRisk> exercises;
  const _ExerciseBreakdownCard({required this.exercises});

  @override
  Widget build(BuildContext context) {
    final top = exercises.take(5).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    final maxCount = top.first.recentMistakeCount.clamp(1, 999999);

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Exercises to watch',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 12),
          for (final ex in top) ...[
            _BarRow(
              label: _exerciseLabels[ex.trackedKey] ?? ex.trackedKey,
              value: ex.recentMistakeCount,
              maxValue: maxCount,
              color: bandColor(ex.regionBand),
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Top mistakes — what form errors happen most
// ──────────────────────────────────────────────────────────────────────────────
class _TopMistakesCard extends StatelessWidget {
  final List<MistakeCount> mistakes;
  const _TopMistakesCard({required this.mistakes});

  @override
  Widget build(BuildContext context) {
    final maxCount = mistakes.first.count.clamp(1, 999999);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Most common form errors',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
          ),
          const SizedBox(height: 12),
          for (final m in mistakes) ...[
            _BarRow(
              label: _mistakeLabels[m.key] ?? m.key,
              value: m.count,
              maxValue: maxCount,
              color: AppColors.error,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Shared widgets
// ──────────────────────────────────────────────────────────────────────────────
class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.cardBackground,
      borderRadius: BorderRadius.circular(14),
    ),
    child: child,
  );
}

class _BarRow extends StatelessWidget {
  final String label;
  final int value;
  final int maxValue;
  final Color color;
  const _BarRow({
    required this.label,
    required this.value,
    required this.maxValue,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 100,
        child: Text(
          label,
          style: const TextStyle(fontSize: 13),
          overflow: TextOverflow.ellipsis,
        ),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: (value / maxValue).clamp(0.0, 1.0),
            backgroundColor: color.withValues(alpha: 0.08),
            valueColor: AlwaysStoppedAnimation(color.withValues(alpha: 0.6)),
            minHeight: 8,
          ),
        ),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 32,
        child: Text(
          '$value',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: color,
          ),
          textAlign: TextAlign.right,
        ),
      ),
    ],
  );
}

class _AreaChartPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  _AreaChartPainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxV = values.reduce((a, b) => math.max(a, b));
    final minV = values.reduce((a, b) => math.min(a, b));
    final range = math.max(maxV - minV, 0.001);

    final linePath = Path();
    final areaPath = Path();
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : size.width * i / (values.length - 1);
      final y = size.height - ((values[i] - minV) / range * size.height * 0.85);
      if (i == 0) {
        linePath.moveTo(x, y);
        areaPath.moveTo(x, size.height);
        areaPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        areaPath.lineTo(x, y);
      }
    }
    areaPath.lineTo(size.width, size.height);
    areaPath.close();

    canvas.drawPath(
      areaPath,
      Paint()..color = color.withValues(alpha: 0.08),
    );
    canvas.drawPath(
      linePath,
      Paint()
        ..color = color
        ..strokeWidth = 2.5
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Last point dot
    if (values.isNotEmpty) {
      final lastX = size.width;
      final lastY =
          size.height - ((values.last - minV) / range * size.height * 0.85);
      canvas.drawCircle(Offset(lastX, lastY), 4, Paint()..color = color);
      canvas.drawCircle(
        Offset(lastX, lastY),
        6,
        Paint()
          ..color = color.withValues(alpha: 0.2)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AreaChartPainter old) =>
      old.values != values || old.color != color;
}
