import 'dart:math';

import 'package:fit_guard_app/Core/form_checking.dart';
import 'package:flutter_test/flutter_test.dart';

/// Build a pose where the elbow (flexion) angle equals [angleDeg].
/// Shoulder is straight above the elbow; the wrist is placed on a circle around
/// the elbow so the shoulder–elbow–wrist angle is exactly [angleDeg].
Pose poseForElbowAngle(double angleDeg) {
  const sx = 0.5, sy = 0.30; // shoulder
  const ex = 0.5, ey = 0.50; // elbow
  const r = 0.20;
  final a = angleDeg * pi / 180.0;
  final wx = ex + r * sin(a);
  final wy = ey - r * cos(a);

  final lm = List<PoseLandmark>.generate(
    33,
    (i) => PoseLandmark(x: 0.5, y: 0.5, z: 0, visibility: 0.95, type: i),
  );
  void put(int idx, double x, double y) =>
      lm[idx] = PoseLandmark(x: x, y: y, z: 0, visibility: 0.95, type: idx);

  // Both arms identical so either limb is "active".
  put(Pose.LEFT_SHOULDER, sx, sy);
  put(Pose.RIGHT_SHOULDER, sx, sy);
  put(Pose.LEFT_ELBOW, ex, ey);
  put(Pose.RIGHT_ELBOW, ex, ey);
  put(Pose.LEFT_WRIST, wx, wy);
  put(Pose.RIGHT_WRIST, wx, wy);
  put(Pose.LEFT_HIP, 0.5, 0.78);
  put(Pose.RIGHT_HIP, 0.5, 0.78);
  return Pose(landmarks: lm);
}

void main() {
  test('CurlProcessor counts reps from a clean synthetic curl', () {
    final proc = CurlProcessor(
      thresholds: ExerciseThresholds(
        data: {'down_angle': 120.0, 'up_angle': 90.0, 'error_elbow_drift': 40.0},
      ),
    );

    const framesPerRep = 24;
    const reps = 3;
    final total = framesPerRep * reps;

    for (var i = 0; i < total; i++) {
      // Oscillate the elbow angle 160 (down) <-> 40 (up).
      final angle = 100 + 60 * cos(2 * pi * i / framesPerRep);
      // Use a square frame so the synthetic angle is preserved exactly.
      proc.addFrame(poseForElbowAngle(angle), 1.0, 1.0);

      if (i % 4 == 0) {
        // ignore: avoid_print
        print(
          'frame $i  rawAngle=${angle.toStringAsFixed(0)}  '
          'state=${proc.currentState}  reps=${proc.reps}',
        );
      }
    }

    // ignore: avoid_print
    print('FINAL reps=${proc.reps}  improper=${proc.improperReps}');
    expect(proc.reps, greaterThan(0), reason: 'engine should count clean reps');
  });
}
