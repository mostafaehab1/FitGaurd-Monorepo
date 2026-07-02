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

Pose poseForCurlWithBackLean(double angleDeg) {
  const sx = 0.68, sy = 0.30; // shoulder shifted forward vs hip
  const ex = 0.68, ey = 0.50;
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

Pose poseForSquatKneeValgus() {
  final lm = List<PoseLandmark>.generate(
    33,
    (i) => PoseLandmark(x: 0.5, y: 0.5, z: 0, visibility: 0.95, type: i),
  );
  void put(int idx, double x, double y) =>
      lm[idx] = PoseLandmark(x: x, y: y, z: 0, visibility: 0.95, type: idx);

  put(Pose.LEFT_SHOULDER, 0.44, 0.25);
  put(Pose.RIGHT_SHOULDER, 0.56, 0.25);
  put(Pose.LEFT_HIP, 0.44, 0.50);
  put(Pose.RIGHT_HIP, 0.56, 0.50);
  put(Pose.LEFT_KNEE, 0.49, 0.70);
  put(Pose.RIGHT_KNEE, 0.51, 0.70);
  put(Pose.LEFT_ANKLE, 0.30, 0.90);
  put(Pose.RIGHT_ANKLE, 0.70, 0.90);
  return Pose(landmarks: lm);
}

Pose poseWithoutVisibleLowerBody() {
  final lm = List<PoseLandmark>.generate(
    33,
    (i) => PoseLandmark(x: 0.5, y: 0.5, z: 0, visibility: 0.05, type: i),
  );
  return Pose(landmarks: lm);
}

Pose poseForStablePull() {
  final lm = List<PoseLandmark>.generate(
    33,
    (i) => PoseLandmark(x: 0.5, y: 0.5, z: 0, visibility: 0.95, type: i),
  );
  void put(int idx, double x, double y) =>
      lm[idx] = PoseLandmark(x: x, y: y, z: 0, visibility: 0.95, type: idx);

  put(Pose.LEFT_SHOULDER, 0.42, 0.30);
  put(Pose.RIGHT_SHOULDER, 0.58, 0.30);
  put(Pose.LEFT_HIP, 0.42, 0.75);
  put(Pose.RIGHT_HIP, 0.58, 0.75);
  put(Pose.LEFT_ELBOW, 0.40, 0.48);
  put(Pose.RIGHT_ELBOW, 0.60, 0.48);
  put(Pose.LEFT_WRIST, 0.38, 0.66);
  put(Pose.RIGHT_WRIST, 0.62, 0.66);
  return Pose(landmarks: lm);
}

Pose fullBodyStandingPose() {
  final lm = List<PoseLandmark>.generate(
    33,
    (i) => PoseLandmark(x: 0.5, y: 0.5, z: 0, visibility: 0.95, type: i),
  );
  void put(int idx, double x, double y, {double visibility = 0.95}) => lm[idx] =
      PoseLandmark(x: x, y: y, z: 0, visibility: visibility, type: idx);

  put(Pose.LEFT_SHOULDER, 0.42, 0.20);
  put(Pose.RIGHT_SHOULDER, 0.58, 0.20);
  put(Pose.LEFT_ELBOW, 0.38, 0.38);
  put(Pose.RIGHT_ELBOW, 0.62, 0.38);
  put(Pose.LEFT_WRIST, 0.34, 0.55);
  put(Pose.RIGHT_WRIST, 0.66, 0.55);
  put(Pose.LEFT_HIP, 0.44, 0.50);
  put(Pose.RIGHT_HIP, 0.56, 0.50);
  put(Pose.LEFT_KNEE, 0.44, 0.72);
  put(Pose.RIGHT_KNEE, 0.56, 0.72);
  put(Pose.LEFT_ANKLE, 0.44, 0.90);
  put(Pose.RIGHT_ANKLE, 0.56, 0.90);
  put(Pose.LEFT_FOOT_INDEX, 0.40, 0.96);
  put(Pose.RIGHT_FOOT_INDEX, 0.60, 0.96);
  return Pose(landmarks: lm);
}

void main() {
  test('Pose gate requires all full-body landmarks to be visible', () {
    final pose = fullBodyStandingPose();

    expect(pose.hasFullBodyVisible(), isTrue);
    expect(pose.isStandingUpright(), isTrue);

    final hiddenAnkle = Pose(
      landmarks: List<PoseLandmark>.generate(33, (index) {
        final landmark = pose[index]!;
        return PoseLandmark(
          x: landmark.x,
          y: landmark.y,
          z: landmark.z,
          visibility: index == Pose.LEFT_ANKLE ? 0.1 : landmark.visibility,
          type: landmark.type,
        );
      }),
    );

    expect(hiddenAnkle.hasFullBodyVisible(), isFalse);
    expect(hiddenAnkle.isStandingUpright(), isFalse);
  });

  test('CurlProcessor counts reps from a clean synthetic curl', () {
    final proc = CurlProcessor(
      thresholds: ExerciseThresholds(
        data: {
          'down_angle': 120.0,
          'up_angle': 90.0,
          'error_elbow_drift': 40.0,
        },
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

  test('CurlProcessor counts back-lean curl reps as wrong reps', () {
    final proc = CurlProcessor(
      thresholds: ExerciseThresholds(
        data: {
          'down_angle': 120.0,
          'up_angle': 90.0,
          'error_elbow_drift': 40.0,
          'error_back_lean': 10.0,
        },
      ),
    );

    const framesPerRep = 24;
    for (var i = 0; i < framesPerRep; i++) {
      final angle = 100 + 60 * cos(2 * pi * i / framesPerRep);
      proc.addFrame(poseForCurlWithBackLean(angle), 1.0, 1.0);
    }

    expect(proc.getFeedback(), contains(startsWith('BACK LEAN')));
    expect(proc.reps, 0, reason: 'leaning curl must not count as correct');
    expect(proc.improperReps, 1);
    expect(
      proc.compileMistakes().map((m) => m.categoryKey),
      isNot(contains('back_lean')),
      reason: 'curl back lean is local-only until backend supports that key',
    );
  });

  test(
    'SquatProcessor clears stale feedback when lower body is not visible',
    () {
      final proc = SquatProcessor(
        thresholds: ExerciseThresholds(
          data: {
            'start_angle': 150.0,
            'depth_angle': 75.0,
            'error_back_lean': 50.0,
            'error_knee_valgus': 0.85,
          },
        ),
      );

      proc.addFrame(poseForSquatKneeValgus(), 1.0, 1.0);
      expect(proc.getFeedback(), contains('KNEES CAVING IN'));

      proc.addFrame(poseWithoutVisibleLowerBody(), 1.0, 1.0);
      expect(proc.getFeedback(), isEmpty);
    },
  );

  test('PullProcessor does not flag an upright torso as excessive lean', () {
    final proc = PullProcessor(
      thresholds: ExerciseThresholds(
        data: {
          'contracted_angle': 50.0,
          'extended_angle': 150.0,
          'max_lean': 30.0,
        },
      ),
    );

    proc.addFrame(poseForStablePull(), 1.0, 1.0);

    expect(proc.getFeedback(), isNot(contains('KEEP TORSO STABLE')));
    expect(proc.getFeedback(), isNot(contains(startsWith('TORSO LEAN'))));
  });
}
