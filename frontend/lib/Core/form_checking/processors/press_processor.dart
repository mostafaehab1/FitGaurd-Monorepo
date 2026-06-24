import '../models/pose_landmark.dart';
import '../engines/form_engine.dart';
import '../utils/form_math.dart';

/// Press form checker (Push-up, Chest Press Machine)
/// Detects: hip_sag (pushup), incomplete_press (machine)
class PressProcessor extends FormEngine {
  // Angles and measurements
  Map<String, double> angles = {};
  Map<String, double> bodyLines = {};
  List<String> activeLimbs = [];
  bool isMachineMode = false;

  // Tracking state
  Map<String, bool> hasPeaked = {'left': false, 'right': false};
  Map<String, int> subReps = {'left': 0, 'right': 0};
  Map<String, String> limbStates = {'left': 's1', 'right': 's1'};
  Map<String, double> minAngles = {'left': 180.0, 'right': 180.0};
  bool hasSeenStartPosition = false;

  // Mistake tracking
  Map<String, int> mistakeCounts = {};
  final int intentBuffer = 15;

  PressProcessor({required super.thresholds}) {
    displayText = {0: false, 1: false, 4: false};
    isMachineMode = thresholds.contains('machine_mode');
  }

  @override
  void calculateAngles(Pose pose, double frameWidth, double frameHeight) {
    activeLimbs = _getActiveLimbs(pose);
    bodyLines = {};

    for (final side in activeLimbs) {
      final features = FormMath.getLandmarkFeatures(
        pose: pose,
        side: side,
        frameWidth: frameWidth,
        frameHeight: frameHeight,
      );

      // Calculate elbow angle (shoulder-wrist-elbow)
      final rawAngle = FormMath.findAngle(
        features.shoulder,
        features.wrist,
        features.elbow,
      );
      if (angles.containsKey(side)) {
        angles[side] = (0.4 * rawAngle) + (0.6 * angles[side]!);
      } else {
        angles[side] = rawAngle;
      }

      // Calculate body line (for hip sag detection on pushup)
      bodyLines[side] = FormMath.findAngle(
        features.shoulder,
        features.ankle,
        features.hip,
      );
    }
  }

  @override
  void checkForm() {
    if (isMachineMode) {
      // Machine mode: only check for incomplete press
      final startAngle = thresholds.getDouble('start_angle');
      for (final side in activeLimbs) {
        final angle = angles[side];
        if (angle != null && angle < startAngle) {
          displayText[1] = true;
          incorrectPosture = true;
          mistakeCounts['incomplete_press'] =
              (mistakeCounts['incomplete_press'] ?? 0) + 1;
        }
      }
    } else {
      // Free-form (pushup): check for hip sag
      final hipSagThresh = thresholds.getDouble('error_hip_sag');
      for (final side in activeLimbs) {
        final bodyLine = bodyLines[side];
        if (bodyLine != null && bodyLine < hipSagThresh) {
          displayText[0] = true;
          incorrectPosture = true;
          mistakeCounts['hip_sag'] = (mistakeCounts['hip_sag'] ?? 0) + 1;
        }
      }
    }
  }

  @override
  String getState() {
    if (activeLimbs.isEmpty) return currentState;

    for (final side in activeLimbs) {
      final angle = angles[side];
      if (angle != null) {
        limbStates[side] = _getLimbState(angle);
      }
    }

    return limbStates[activeLimbs[0]] ?? 's1';
  }

  @override
  void addFrame(Pose pose, double frameWidth, double frameHeight) {
    calculateAngles(pose, frameWidth, frameHeight);

    if (activeLimbs.isEmpty) {
      return;
    }

    checkForm();

    final newState = getState();
    prevState = currentState;
    currentState = newState;
    updateStateSequence(newState);

    bool registeredGoodRep = false;
    bool registeredErrorRep = false;

    for (final side in activeLimbs) {
      final angle = angles[side];
      if (angle == null) continue;

      limbStates[side] = _getLimbState(angle);

      if (limbStates[side] == 's2' || limbStates[side] == 's3') {
        if (hasSeenStartPosition) {
          minAngles[side] = minAngles[side]! < angle ? minAngles[side]! : angle;
          if (limbStates[side] == 's3') {
            hasPeaked[side] = true;
          }
        }
      } else if (limbStates[side] == 's1') {
        if (!hasSeenStartPosition) {
          hasSeenStartPosition = true;
        }

        if (hasPeaked[side]!) {
          if (!incorrectPosture) {
            subReps[side] = subReps[side]! + 1;
            registeredGoodRep = true;
          } else {
            registeredErrorRep = true;
          }
          hasPeaked[side] = false;
        }

        minAngles[side] = 180.0;
      }
    }

    if (registeredGoodRep) {
      final side = activeLimbs[0];
      reps = subReps[side]!;
    }

    if (registeredErrorRep) {
      improperReps += 1;
    }

    if (limbStates.values.every((s) => s == 's1')) {
      incorrectPosture = false;
    }
  }

  // ========== Private Methods ==========

  List<String> _getActiveLimbs(Pose pose) {
    const visThresh = 0.65;

    final leftElbow = pose[Pose.LEFT_ELBOW];
    final rightElbow = pose[Pose.RIGHT_ELBOW];

    if (leftElbow == null || rightElbow == null) {
      return [];
    }

    final active = <String>[];
    if (leftElbow.visibility > visThresh) active.add('left');
    if (rightElbow.visibility > visThresh) active.add('right');

    return active;
  }

  String _getLimbState(double angle) {
    final startThresh = thresholds.getDouble('start_angle');
    final bottomThresh = thresholds.getDouble('bottom_angle');

    if (angle >= startThresh) {
      return 's1'; // Locked out
    } else if (angle <= bottomThresh) {
      return 's3'; // At chest
    } else {
      return 's2'; // Moving
    }
  }

  @override
  String getFeedbackText(int key) {
    switch (key) {
      case 0:
        return "FIX HIPS / BACK";
      case 1:
        return "LOCK OUT ARMS";
      case 4:
        return "GO LOWER";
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
