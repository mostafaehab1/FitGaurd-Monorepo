import 'package:fit_guard_app/Core/form_checking.dart';
import 'package:flutter/material.dart';

/// Draws a clean skeleton overlay + a framing guide on top of the camera/video
/// preview, so the user can see they're detected and line themselves up.
///
/// Landmark coordinates are normalised (0..1) in the upright image space, so we
/// map them straight onto the preview box. Front cameras are mirrored, so we
/// flip X to match what the user sees.
class PoseOverlayPainter extends CustomPainter {
  final Pose? pose;
  final bool mirror;
  final Color color;

  /// Minimum landmark confidence before we draw it.
  static const double _minVisibility = 0.4;

  /// MediaPipe connections we care about (torso + limbs; face omitted on purpose).
  static const List<List<int>> _connections = [
    [Pose.LEFT_SHOULDER, Pose.RIGHT_SHOULDER],
    [Pose.LEFT_SHOULDER, Pose.LEFT_ELBOW],
    [Pose.LEFT_ELBOW, Pose.LEFT_WRIST],
    [Pose.RIGHT_SHOULDER, Pose.RIGHT_ELBOW],
    [Pose.RIGHT_ELBOW, Pose.RIGHT_WRIST],
    [Pose.LEFT_SHOULDER, Pose.LEFT_HIP],
    [Pose.RIGHT_SHOULDER, Pose.RIGHT_HIP],
    [Pose.LEFT_HIP, Pose.RIGHT_HIP],
    [Pose.LEFT_HIP, Pose.LEFT_KNEE],
    [Pose.LEFT_KNEE, Pose.LEFT_ANKLE],
    [Pose.LEFT_ANKLE, Pose.LEFT_FOOT_INDEX],
    [Pose.RIGHT_HIP, Pose.RIGHT_KNEE],
    [Pose.RIGHT_KNEE, Pose.RIGHT_ANKLE],
    [Pose.RIGHT_ANKLE, Pose.RIGHT_FOOT_INDEX],
  ];

  const PoseOverlayPainter({
    required this.pose,
    required this.mirror,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    _paintFramingGuide(canvas, size);
    final current = pose;
    if (current == null) return;

    Offset? at(int index) {
      final lm = current[index];
      if (lm == null || lm.visibility < _minVisibility) return null;
      final nx = mirror ? (1 - lm.x) : lm.x;
      return Offset(nx.clamp(0.0, 1.0) * size.width, lm.y.clamp(0.0, 1.0) * size.height);
    }

    final bonePaint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    // Bones
    for (final c in _connections) {
      final a = at(c[0]);
      final b = at(c[1]);
      if (a != null && b != null) canvas.drawLine(a, b, bonePaint);
    }

    // Joints
    final jointFill = Paint()..color = Colors.white;
    final jointRing = Paint()
      ..color = color
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 33; i++) {
      final p = at(i);
      if (p == null) continue;
      canvas.drawCircle(p, 5, jointFill);
      canvas.drawCircle(p, 5, jointRing);
    }
  }

  /// Subtle corner brackets that say "stand so you fill this area".
  void _paintFramingGuide(Canvas canvas, Size size) {
    final guide = Paint()
      ..color = Colors.white.withValues(alpha: 0.45)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final inset = size.shortestSide * 0.08;
    final len = size.shortestSide * 0.10;
    final l = inset, t = inset, r = size.width - inset, b = size.height - inset;
    // top-left
    canvas.drawLine(Offset(l, t), Offset(l + len, t), guide);
    canvas.drawLine(Offset(l, t), Offset(l, t + len), guide);
    // top-right
    canvas.drawLine(Offset(r, t), Offset(r - len, t), guide);
    canvas.drawLine(Offset(r, t), Offset(r, t + len), guide);
    // bottom-left
    canvas.drawLine(Offset(l, b), Offset(l + len, b), guide);
    canvas.drawLine(Offset(l, b), Offset(l, b - len), guide);
    // bottom-right
    canvas.drawLine(Offset(r, b), Offset(r - len, b), guide);
    canvas.drawLine(Offset(r, b), Offset(r, b - len), guide);
  }

  @override
  bool shouldRepaint(covariant PoseOverlayPainter oldDelegate) =>
      oldDelegate.pose != pose ||
      oldDelegate.mirror != mirror ||
      oldDelegate.color != color;
}
