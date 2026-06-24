import 'dart:math' as math;

import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/features/progress/screens/history_screen.dart';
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
    setState(() {
      _future = _load();
    });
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
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: _Stat('Workouts', '${summary.completedWorkouts}'),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: _Stat('Reps', '${summary.totalReps}')),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _Stat(
                      'Accuracy',
                      '${(summary.accuracy * 100).round()}%',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _Chart(
                title: 'Accuracy trend',
                points: accuracy,
                color: AppColors.success,
              ),
              const SizedBox(height: 12),
              _Chart(
                title: 'Risk trend',
                points: riskTrend,
                color: AppColors.warning,
              ),
              const SizedBox(height: 18),
              const Text(
                'Injury risk',
                style: TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              if (risk.insufficientData)
                const _Info('Not enough tracked sessions yet.')
              else if (risk.regions.isEmpty)
                const _Info('No current risk regions.')
              else
                ...risk.regions.map((item) => _RiskCard(item: item)),
              if (summary.topMistakes.isNotEmpty) ...[
                const SizedBox(height: 16),
                const Text('Top mistakes'),
                ...summary.topMistakes.map(
                  (item) => ListTile(
                    title: Text(item.key),
                    trailing: Text('${item.count}'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    ),
  );
}

class _Stat extends StatelessWidget {
  final String label;
  final String value;
  const _Stat(this.label, this.value);
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    color: AppColors.cardBackground,
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(color: AppColors.textSecondary)),
      ],
    ),
  );
}

class _Chart extends StatelessWidget {
  final String title;
  final List<TrendPoint> points;
  final Color color;
  const _Chart({
    required this.title,
    required this.points,
    required this.color,
  });
  @override
  Widget build(BuildContext context) => Container(
    height: 175,
    padding: const EdgeInsets.all(16),
    color: AppColors.cardBackground,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Expanded(
          child: points.isEmpty
              ? const Center(child: Text('No data yet'))
              : CustomPaint(
                  size: Size.infinite,
                  painter: _LinePainter(
                    points.map((point) => point.value).toList(),
                    color,
                  ),
                ),
        ),
      ],
    ),
  );
}

class _LinePainter extends CustomPainter {
  final List<double> values;
  final Color color;
  _LinePainter(this.values, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = values.reduce((a, b) => math.max(a, b).toDouble());
    final minValue = values.reduce((a, b) => math.min(a, b).toDouble());
    final range = math.max(maxValue - minValue, .001).toDouble();
    final path = Path();
    for (var index = 0; index < values.length; index++) {
      final x = values.length == 1
          ? size.width / 2
          : size.width * index / (values.length - 1);
      final y =
          size.height - ((values[index] - minValue) / range * size.height);
      index == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _LinePainter oldDelegate) =>
      oldDelegate.values != values || oldDelegate.color != color;
}

class _RiskCard extends StatelessWidget {
  final RiskAlert item;
  const _RiskCard({required this.item});
  Color get color => switch (item.band) {
    'high' => AppColors.error,
    'elevated' => AppColors.warning,
    'moderate' => AppColors.info,
    _ => AppColors.success,
  };
  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.cardBackground,
    child: ListTile(
      leading: Icon(Icons.health_and_safety, color: color),
      title: Text('${item.region} - ${item.band}'),
      subtitle: Text(item.cue),
    ),
  );
}

class _Info extends StatelessWidget {
  final String text;
  const _Info(this.text);
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(text, style: const TextStyle(color: AppColors.textSecondary)),
  );
}
