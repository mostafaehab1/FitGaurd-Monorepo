import '../models/pose_landmark.dart';
import '../engines/form_engine.dart';
import '../utils/form_math.dart';

/// Hold form checker (Plank, Wall Sit)
/// Detects: body_line_deviation
class HoldProcessor extends FormEngine {
  // Angles and measurements
  Map<String, double> bodyAngles = {};
  List<String> activeLimbs = [];

  // Hold timing
  int holdFrames = 0;
  int holdThresholdFrames = 30; // 30 frames ~ 1 second at 30fps

  // Mistake tracking
  Map<String, int> mistakeCounts = {};
  int _deviationFrames = 0;
  static const int _minimumDeviationFrames = 5;

  HoldProcessor({required super.thresholds}) {
    displayText = {0: false};
  }

  @override
  void calculateAngles(Pose pose, double frameWidth, double frameHeight) {
    activeLimbs = _getActiveLimbs(pose);
    bodyAngles = {};

    for (final side in activeLimbs) {
      final features = FormMath.getLandmarkFeatures(
        pose: pose,
        side: side,
        frameWidth: frameWidth,
        frameHeight: frameHeight,
      );

      // For plank: measure body line (shoulder-hip-ankle)
      // For wall sit: measure knee angle (hip-ankle-knee)
      final bodyAngle = FormMath.findAngle(
        features.shoulder,
        features.ankle,
        features.hip,
      );

      bodyAngles[side] = bodyAngle;
    }
  }

  @override
  void checkForm() {
    final targetAngle = thresholds.getDouble('target_angle');
    final tolerance = thresholds.getDouble('tolerance');

    var hasDeviation = false;
    for (final side in activeLimbs) {
      final angle = bodyAngles[side];
      if (angle != null) {
        final deviation = (angle - targetAngle).abs();
        if (deviation > tolerance) {
          hasDeviation = true;
          break;
        }
      }
    }

    displayText[0] = hasDeviation;
    if (hasDeviation) {
      _deviationFrames++;
      if (_deviationFrames >= _minimumDeviationFrames) {
        incorrectPosture = true;
      }
    } else {
      _deviationFrames = 0;
      incorrectPosture = false;
    }
  }

  @override
  String getState() {
    // For holds, we track time held rather than reps
    // s1 = not started, s2 = holding, s3 = finished

    if (activeLimbs.isEmpty) {
      return 's1';
    }

    // Check if in proper form position
    if (!incorrectPosture) {
      if (holdFrames == 0) {
        return 's2'; // Just started holding
      } else if (holdFrames >= holdThresholdFrames) {
        return 's3'; // Held long enough to count
      } else {
        return 's2'; // Still holding
      }
    }

    return 's1';
  }

  @override
  void addFrame(Pose pose, double frameWidth, double frameHeight) {
    calculateAngles(pose, frameWidth, frameHeight);

    if (activeLimbs.isEmpty) {
      holdFrames = 0;
      reps = 0;
      return;
    }

    checkForm();

    if (!incorrectPosture) {
      holdFrames++;

      // Count completed holds
      if (holdFrames >= holdThresholdFrames &&
          holdFrames % holdThresholdFrames == 0) {
        reps = (holdFrames ~/ holdThresholdFrames);
      }
    } else {
      if (holdFrames > 0 && holdFrames < holdThresholdFrames) {
        improperReps++;
      }
      holdFrames = 0;
    }
  }

  // ========== Private Methods ==========

  List<String> _getActiveLimbs(Pose pose) {
    const visThresh = 0.65;

    // For holds, check if key landmarks are visible
    final shoulder = pose[Pose.LEFT_SHOULDER];
    final hip = pose[Pose.LEFT_HIP];
    final ankle = pose[Pose.LEFT_ANKLE];

    if (shoulder == null || hip == null || ankle == null) {
      return [];
    }

    if (shoulder.visibility > visThresh &&
        hip.visibility > visThresh &&
        ankle.visibility > visThresh) {
      return ['left'];
    }

    return [];
  }

  @override
  String getFeedbackText(int key) {
    switch (key) {
      case 0:
        return "KEEP BODY STRAIGHT";
      default:
        return "";
    }
  }

  @override
  List<Mistake> compileMistakes() {
    final result = <Mistake>[];
    mistakeCounts.forEach((key, count) {
      result.add(Mistake(categoryKey: key, count: count));
    });
    return result;
  }
}
