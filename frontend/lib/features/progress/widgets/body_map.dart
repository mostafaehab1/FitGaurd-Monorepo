import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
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

class BodyMapWidget extends StatelessWidget {
  final List<RegionRisk> regions;
  const BodyMapWidget({super.key, required this.regions});

  @override
  Widget build(BuildContext context) {
    final byName = <String, RegionRisk>{};
    for (final r in regions) {
      byName[r.region.toLowerCase()] = r;
    }
    return SizedBox(
      height: 320,
      child: LayoutBuilder(
        builder: (context, constraints) => CustomPaint(
          size: Size(constraints.maxWidth, 320),
          painter: _BodyPainter(byName),
        ),
      ),
    );
  }
}

class _BodyPainter extends CustomPainter {
  final Map<String, RegionRisk> byName;
  _BodyPainter(this.byName);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final h = size.height;
    final silhouette = Paint()..color = const Color(0xFFE5E7EB);

    // Head
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx, h * 0.06), width: 36, height: 40),
      silhouette,
    );
    // Neck
    canvas.drawRect(
      Rect.fromCenter(center: Offset(cx, h * 0.11), width: 14, height: h * 0.03),
      silhouette,
    );
    // Torso
    final torso = Path()
      ..moveTo(cx - 42, h * 0.13)
      ..lineTo(cx + 42, h * 0.13)
      ..lineTo(cx + 34, h * 0.48)
      ..lineTo(cx - 34, h * 0.48)
      ..close();
    canvas.drawPath(torso, silhouette);
    // Left arm
    _drawLimb(canvas, silhouette, cx - 42, h * 0.14, cx - 60, h * 0.40, 10);
    // Right arm
    _drawLimb(canvas, silhouette, cx + 42, h * 0.14, cx + 60, h * 0.40, 10);
    // Left leg
    _drawLimb(canvas, silhouette, cx - 20, h * 0.48, cx - 24, h * 0.88, 14);
    // Right leg
    _drawLimb(canvas, silhouette, cx + 20, h * 0.48, cx + 24, h * 0.88, 14);

    // Risk zones — draw colored overlays + labels on the right
    const zones = <String, _ZoneSpec>{
      'shoulder': _ZoneSpec(yFrac: 0.14, w: 84, h: 18, label: 'Shoulders'),
      'elbow': _ZoneSpec(yFrac: 0.34, w: 130, h: 16, label: 'Elbows'),
      'lower back': _ZoneSpec(yFrac: 0.38, w: 54, h: 28, label: 'Lower back'),
      'knee': _ZoneSpec(yFrac: 0.64, w: 68, h: 20, label: 'Knees'),
    };

    final labelStyle = TextStyle(fontSize: 12, fontWeight: FontWeight.w600);
    final subStyle = TextStyle(fontSize: 10);

    for (final entry in zones.entries) {
      final risk = byName[entry.key];
      final zone = entry.value;
      final color = risk != null ? bandColor(risk.band) : const Color(0xFFD1D5DB);
      final alpha = risk != null ? 0.50 : 0.15;
      final rect = Rect.fromCenter(
        center: Offset(cx, h * zone.yFrac),
        width: zone.w.toDouble(),
        height: zone.h.toDouble(),
      );

      // Glow
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect.inflate(6), const Radius.circular(16)),
        Paint()
          ..color = color.withValues(alpha: alpha * 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
      );
      // Spot
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(12)),
        Paint()..color = color.withValues(alpha: alpha),
      );

      // Label on the right side
      if (risk != null) {
        final labelX = cx + 90.0;
        final labelY = h * zone.yFrac;

        // Leader line
        canvas.drawLine(
          Offset(rect.right, labelY),
          Offset(labelX - 4, labelY),
          Paint()
            ..color = color.withValues(alpha: 0.4)
            ..strokeWidth = 1,
        );

        final tp = TextPainter(
          text: TextSpan(
            text: zone.label,
            style: labelStyle.copyWith(color: color),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(labelX, labelY - tp.height - 1));

        final bandLabel =
            '${risk.band[0].toUpperCase()}${risk.band.substring(1)} · ${risk.score.round()}%';
        final tp2 = TextPainter(
          text: TextSpan(
            text: bandLabel,
            style: subStyle.copyWith(color: color.withValues(alpha: 0.8)),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp2.paint(canvas, Offset(labelX, labelY + 2));
      }
    }
  }

  void _drawLimb(
    Canvas canvas,
    Paint paint,
    double x1,
    double y1,
    double x2,
    double y2,
    double w,
  ) {
    final path = Path();
    final dx = (x2 - x1);
    final dy = (y2 - y1);
    final len = (dx * dx + dy * dy);
    final nx = -dy / len * w * 40;
    final ny = dx / len * w * 40;
    path.moveTo(x1 - nx, y1 - ny);
    path.lineTo(x1 + nx, y1 + ny);
    path.lineTo(x2 + nx * 0.7, y2 + ny * 0.7);
    path.lineTo(x2 - nx * 0.7, y2 - ny * 0.7);
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _BodyPainter old) => true;
}

class _ZoneSpec {
  final double yFrac;
  final int w;
  final int h;
  final String label;
  const _ZoneSpec({
    required this.yFrac,
    required this.w,
    required this.h,
    required this.label,
  });
}
