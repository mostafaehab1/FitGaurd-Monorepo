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
        final hasHotRegions = risk.regions.any(
          (r) => r.band == 'elevated' || r.band == 'high',
        );
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 100),
            children: [
              _HeaderHero(summary: summary),
              const SizedBox(height: 14),
              _AccuracyTrendCard(points: accuracy, summary: summary),
              const SizedBox(height: 12),
              _RiskCard(risk: risk, riskTrend: riskTrend),
              if (!risk.insufficientData) ...[
                const SizedBox(height: 12),
                _BodyMapCard(risk: risk),
                if (hasHotRegions) ...[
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
// Header hero — gradient card with an accuracy gauge + activity stats
// ──────────────────────────────────────────────────────────────────────────────
class _HeaderHero extends StatelessWidget {
  final ProgressSummaryData summary;
  const _HeaderHero({required this.summary});

  String get _reps => summary.totalReps > 999
      ? '${(summary.totalReps / 1000).toStringAsFixed(1)}k'
      : '${summary.totalReps}';

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(
      gradient: AppColors.primaryGradient,
      borderRadius: BorderRadius.circular(20),
      boxShadow: [
        BoxShadow(
          color: AppColors.primary.withValues(alpha: 0.28),
          blurRadius: 22,
          offset: const Offset(0, 10),
        ),
      ],
    ),
    child: Row(
      children: [
        _RingGauge(
          value: summary.accuracy,
          size: 96,
          stroke: 9,
          color: Colors.white,
          trackColor: Colors.white.withValues(alpha: 0.25),
          center: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${(summary.accuracy * 100).round()}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              Text(
                '% form',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 18),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Training overview',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                summary.completedWorkouts == 0
                    ? 'Complete a tracked workout to begin'
                    : 'Form accuracy across your tracked work',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  _HeroStat(value: '${summary.completedWorkouts}', label: 'Workouts'),
                  _heroDivider(),
                  _HeroStat(
                    value: '${summary.workoutsLast7Days}',
                    label: 'This week',
                  ),
                  _heroDivider(),
                  _HeroStat(value: _reps, label: 'Reps'),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );

  Widget _heroDivider() => Container(
    width: 1,
    height: 26,
    color: Colors.white.withValues(alpha: 0.22),
  );
}

class _HeroStat extends StatelessWidget {
  final String value;
  final String label;
  const _HeroStat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withValues(alpha: 0.85),
            fontSize: 10.5,
          ),
        ),
      ],
    ),
  );
}

// ──────────────────────────────────────────────────────────────────────────────
// Accuracy trend
// ──────────────────────────────────────────────────────────────────────────────
class _AccuracyTrendCard extends StatelessWidget {
  final List<TrendPoint> points;
  final ProgressSummaryData summary;
  const _AccuracyTrendCard({required this.points, required this.summary});

  @override
  Widget build(BuildContext context) {
    final color = summary.accuracy >= 0.8
        ? AppColors.success
        : summary.accuracy >= 0.6
        ? AppColors.warning
        : AppColors.error;
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle(
            icon: Icons.timeline_rounded,
            title: 'Form accuracy',
          ),
          const SizedBox(height: 4),
          Text(
            summary.totalReps == 0
                ? 'No reps recorded yet'
                : '${summary.correctReps} of ${summary.totalReps} reps clean',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 104,
            child: points.isEmpty
                ? const _EmptyChart('Complete a tracked workout to start')
                : CustomPaint(
                    size: Size.infinite,
                    painter: _AreaChartPainter(
                      points.map((p) => p.value).toList(),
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
// Injury risk — radial score gauge + band + sparkline
// ──────────────────────────────────────────────────────────────────────────────
class _RiskCard extends StatelessWidget {
  final RiskProfileData risk;
  final List<TrendPoint> riskTrend;
  const _RiskCard({required this.risk, required this.riskTrend});

  static const _blurb = <String, String>{
    'low': 'Great — your movement patterns look safe. Keep it up.',
    'moderate': 'Some strain is building. Keep an eye on your form.',
    'elevated': 'Elevated strain. Ease the load and use the cues below.',
    'high': 'High strain. Prioritise recovery and clean technique.',
  };

  @override
  Widget build(BuildContext context) {
    if (risk.insufficientData) {
      final remaining = math.max(
        risk.minSessions - risk.sessionsConsidered,
        0,
      );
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
                Icons.shield_moon_outlined,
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
                    remaining == 0
                        ? 'Analyzing your sessions…'
                        : '$remaining more tracked session${remaining == 1 ? '' : 's'} to unlock',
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
              _RingGauge(
                value: (risk.overallScore / 100).clamp(0.0, 1.0),
                size: 84,
                stroke: 8,
                color: color,
                trackColor: color.withValues(alpha: 0.12),
                center: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${risk.overallScore.round()}',
                      style: TextStyle(
                        color: color,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1,
                      ),
                    ),
                    const Text(
                      'risk',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Injury risk',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),
                        _BandPill(band: risk.overallBand, trend: risk.overallTrend),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _blurb[risk.overallBand] ??
                          'Tracking your movement patterns.',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (riskTrend.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(height: 1, color: AppColors.borderLight),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text(
                  'Trend',
                  style: TextStyle(
                    color: AppColors.textTertiary,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: SizedBox(
                    height: 40,
                    child: CustomPaint(
                      size: Size.infinite,
                      painter: _AreaChartPainter(
                        riskTrend.map((p) => p.value).toList(),
                        color,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _BandPill extends StatelessWidget {
  final String band;
  final String trend;
  const _BandPill({required this.band, required this.trend});

  @override
  Widget build(BuildContext context) {
    final color = bandColor(band);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            band.isEmpty
                ? '—'
                : '${band[0].toUpperCase()}${band.substring(1)}',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.bold,
              fontSize: 12,
            ),
          ),
          const SizedBox(width: 3),
          Icon(trendIcon(trend), color: color, size: 13),
        ],
      ),
    );
  }
}

// ──────────────────────────────────────────────────────────────────────────────
// Body map
// ──────────────────────────────────────────────────────────────────────────────
class _BodyMapCard extends StatelessWidget {
  final RiskProfileData risk;
  const _BodyMapCard({required this.risk});

  @override
  Widget build(BuildContext context) => _Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _CardTitle(
          icon: Icons.accessibility_new_rounded,
          title: 'Risk by body region',
        ),
        const SizedBox(height: 10),
        BodyMapWidget(regions: risk.regions),
      ],
    ),
  );
}

// ──────────────────────────────────────────────────────────────────────────────
// Actionable insight cards
// ──────────────────────────────────────────────────────────────────────────────
const _cueMap = <String, String>{
  'Shoulder':
      'Add 5 min of shoulder mobility (band pull-aparts, arm circles) before pressing movements.',
  'Elbow':
      'Slow down curling movements. Focus on pinning elbows to your sides and controlling the descent.',
  'Lower back':
      'Prioritize core bracing: practice dead bugs and bird dogs before hinge/squat days.',
  'Knee':
      'Warm up with bodyweight squats to a box. Focus on pushing knees out over toes.',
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
          const _CardTitle(
            icon: Icons.lightbulb_outline_rounded,
            title: 'What to do about it',
            iconColor: AppColors.warning,
          ),
          const SizedBox(height: 14),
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
                          _cueMap[r.region] ??
                              'Focus on controlled movement with lighter weight.',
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
// Exercise breakdown
// ──────────────────────────────────────────────────────────────────────────────
class _ExerciseBreakdownCard extends StatelessWidget {
  final List<ExerciseRisk> exercises;
  const _ExerciseBreakdownCard({required this.exercises});

  @override
  Widget build(BuildContext context) {
    final top = exercises.take(5).toList();
    if (top.isEmpty) return const SizedBox.shrink();
    final maxCount = top
        .map((e) => e.recentMistakeCount)
        .fold<int>(1, math.max);

    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle(
            icon: Icons.fitness_center_rounded,
            title: 'Exercises to watch',
          ),
          const SizedBox(height: 14),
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
// Top mistakes
// ──────────────────────────────────────────────────────────────────────────────
class _TopMistakesCard extends StatelessWidget {
  final List<MistakeCount> mistakes;
  const _TopMistakesCard({required this.mistakes});

  @override
  Widget build(BuildContext context) {
    final maxCount = mistakes
        .map((m) => m.count)
        .fold<int>(1, math.max);
    return _Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _CardTitle(
            icon: Icons.report_problem_outlined,
            title: 'Most common form errors',
            iconColor: AppColors.error,
          ),
          const SizedBox(height: 14),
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
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.borderLight),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(alpha: 0.03),
          blurRadius: 12,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

class _CardTitle extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color? iconColor;
  const _CardTitle({required this.icon, required this.title, this.iconColor});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: iconColor ?? AppColors.primary),
      const SizedBox(width: 8),
      Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
      ),
    ],
  );
}

class _EmptyChart extends StatelessWidget {
  final String label;
  const _EmptyChart(this.label);
  @override
  Widget build(BuildContext context) => Center(
    child: Text(
      label,
      style: const TextStyle(color: AppColors.textTertiary),
    ),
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
            valueColor: AlwaysStoppedAnimation(color.withValues(alpha: 0.75)),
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

// ──────────────────────────────────────────────────────────────────────────────
// Radial gauge
// ──────────────────────────────────────────────────────────────────────────────
class _RingGauge extends StatelessWidget {
  final double value; // 0..1
  final double size;
  final double stroke;
  final Color color;
  final Color trackColor;
  final Widget center;
  const _RingGauge({
    required this.value,
    required this.size,
    required this.stroke,
    required this.color,
    required this.trackColor,
    required this.center,
  });

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    height: size,
    child: CustomPaint(
      painter: _GaugePainter(
        value: value.clamp(0.0, 1.0),
        color: color,
        trackColor: trackColor,
        stroke: stroke,
      ),
      child: Center(child: center),
    ),
  );
}

class _GaugePainter extends CustomPainter {
  final double value;
  final Color color;
  final Color trackColor;
  final double stroke;
  _GaugePainter({
    required this.value,
    required this.color,
    required this.trackColor,
    required this.stroke,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - stroke) / 2;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke,
    );

    if (value <= 0) return;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      value * 2 * math.pi,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) =>
      old.value != value ||
      old.color != color ||
      old.trackColor != trackColor ||
      old.stroke != stroke;
}

// ──────────────────────────────────────────────────────────────────────────────
// Area / sparkline chart with gradient fill
// ──────────────────────────────────────────────────────────────────────────────
class _AreaChartPainter extends CustomPainter {
  final List<double> values;
  final Color color;
  _AreaChartPainter(this.values, this.color);

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxV = values.reduce(math.max);
    final minV = values.reduce(math.min);
    final range = math.max(maxV - minV, 0.001);

    final linePath = Path();
    final areaPath = Path();
    for (var i = 0; i < values.length; i++) {
      final x = values.length == 1
          ? size.width / 2
          : size.width * i / (values.length - 1);
      final y =
          size.height - ((values[i] - minV) / range * size.height * 0.82) -
          size.height * 0.08;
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
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            color.withValues(alpha: 0.28),
            color.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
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

    // Endpoint marker
    final lastX = size.width;
    final lastY =
        size.height - ((values.last - minV) / range * size.height * 0.82) -
        size.height * 0.08;
    canvas.drawCircle(
      Offset(lastX, lastY),
      6,
      Paint()
        ..color = color.withValues(alpha: 0.18)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(Offset(lastX, lastY), 3.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _AreaChartPainter old) =>
      old.values != values || old.color != color;
}
