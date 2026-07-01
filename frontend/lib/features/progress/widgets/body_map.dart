import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/features/progress/widgets/muscle_map.dart';
import 'package:flutter/material.dart';

Color bandColor(String band) => switch (band) {
  'high' => AppColors.error,
  'elevated' => AppColors.warning,
  'moderate' => AppColors.info,
  _ => AppColors.success,
};

IconData trendIcon(String trend) => switch (trend) {
  'up' => Icons.arrow_upward_rounded,
  'down' => Icons.arrow_downward_rounded,
  _ => Icons.remove_rounded,
};

String _cap(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

String _bandHex(String band) => switch (band) {
  'high' => '#EF4444',
  'elevated' => '#F59E0B',
  'moderate' => '#2563EB',
  _ => '#22C55E',
};

// Injury-risk regions -> muscle-slug fills (worst band wins per muscle).
Map<String, String> _riskHighlight(List<RegionRisk> regions) {
  const rank = {'moderate': 1, 'elevated': 2, 'high': 3};
  final slugRank = <String, int>{};
  final out = <String, String>{};
  for (final r in regions) {
    final rr = rank[r.band] ?? 0;
    if (rr == 0) continue;
    final slugs = kRegionToSlugs[r.region.toLowerCase().trim()];
    if (slugs == null) continue;
    for (final s in slugs) {
      if (rr > (slugRank[s] ?? 0)) {
        slugRank[s] = rr;
        out[s] = _bandHex(r.band);
      }
    }
  }
  return out;
}

/// Anatomical risk map: front + back muscle figures tinted by injury risk,
/// with a precise per-region readout and a band legend below.
class BodyMapWidget extends StatelessWidget {
  final List<RegionRisk> regions;
  const BodyMapWidget({super.key, required this.regions});

  @override
  Widget build(BuildContext context) {
    final sorted = [...regions]..sort((a, b) => b.score.compareTo(a.score));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 280,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _Figure(regions: regions, front: true)),
              const SizedBox(width: 8),
              Expanded(child: _Figure(regions: regions, front: false)),
            ],
          ),
        ),
        const SizedBox(height: 14),
        if (sorted.isEmpty)
          const Text(
            'No region data yet.',
            style: TextStyle(color: AppColors.textTertiary),
          )
        else
          ...sorted.take(6).map((r) => _RegionRow(region: r)),
        const SizedBox(height: 12),
        const _BandLegend(),
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  final List<RegionRisk> regions;
  final bool front;
  const _Figure({required this.regions, required this.front});

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Expanded(child: MuscleMap(front: front, highlight: _riskHighlight(regions))),
      const SizedBox(height: 4),
      Text(
        front ? 'Front' : 'Back',
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: AppColors.textSecondary,
        ),
      ),
    ],
  );
}

class _RegionRow extends StatelessWidget {
  final RegionRisk region;
  const _RegionRow({required this.region});

  @override
  Widget build(BuildContext context) {
    final color = bandColor(region.band);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 9,
                height: 9,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _cap(region.region),
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Icon(trendIcon(region.trend), size: 13, color: color),
              const SizedBox(width: 5),
              Text(
                '${region.score.round()}%',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: (region.score / 100).clamp(0.0, 1.0),
              minHeight: 5,
              backgroundColor: color.withValues(alpha: 0.10),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _BandLegend extends StatelessWidget {
  const _BandLegend();
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 14,
    runSpacing: 6,
    children: const [
      _LegendDot(color: AppColors.success, label: 'Low'),
      _LegendDot(color: AppColors.info, label: 'Moderate'),
      _LegendDot(color: AppColors.warning, label: 'Elevated'),
      _LegendDot(color: AppColors.error, label: 'High'),
    ],
  );
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});
  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 8,
        height: 8,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
      const SizedBox(width: 5),
      Text(
        label,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
    ],
  );
}
