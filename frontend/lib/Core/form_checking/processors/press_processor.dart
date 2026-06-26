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
  final Map<String, int> _violationFrames = {'hip_sag': 0};
  final Set<String> _repMistakes = {};
  static const int _minimumViolationFrames = 3;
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
      final startAngle = thresholds.getDouble('start_angle');
      for (final side in activeLimbs) {
        final angle = angles[side];
        if (angle != null && angle < startAngle) {
          displayText[1] = true;
          incorrectPosture = true;
          _repMistakes.add('incomplete_press');
        }
      }
    } else {
      final hipSagThresh = thresholds.getDouble('error_hip_sag');
      var hasSag = false;
      for (final side in activeLimbs) {
        final bodyLine = bodyLines[side];
        if (bodyLine != null && bodyLine < hipSagThresh) {
          hasSag = true;
          break;
        }
      }
      _updateViolation('hip_sag', hasSag, displayKey: 0);
    }
  }

  void _updateViolation(String key, bool active, {required int displayKey}) {
    displayText[displayKey] = active;
    if (!active) {
      _violationFrames[key] = 0;
      return;
    }
    _violationFrames[key] = (_violationFrames[key] ?? 0) + 1;
    if (_violationFrames[key]! >= _minimumViolationFrames) {
      incorrectPosture = true;
      _repMistakes.add(key);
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
      _repMistakes.clear();
    }

    if (registeredErrorRep) {
      improperReps += 1;
      for (final mistake in _repMistakes) {
        mistakeCounts[mistake] = (mistakeCounts[mistake] ?? 0) + 1;
      }
      _repMistakes.clear();
    }

    if (limbStates.values.every((s) => s == 's1')) {
      incorrectPosture = false;
      for (final key in _violationFrames.keys) {
        _violationFrames[key] = 0;
      }
    }
  }

  // ========== Private Methods ==========

  List<String> _getActiveLimbs(Pose pose) {
    const visThresh = 0.55;

    final leftShoulder = pose[Pose.LEFT_SHOULDER];
    final leftElbow = pose[Pose.LEFT_ELBOW];
    final leftWrist = pose[Pose.LEFT_WRIST];
    final rightShoulder = pose[Pose.RIGHT_SHOULDER];
    final rightElbow = pose[Pose.RIGHT_ELBOW];
    final rightWrist = pose[Pose.RIGHT_WRIST];

    final active = <String>[];
    if (leftShoulder != null && leftElbow != null && leftWrist != null) {
      final vis =
          (leftShoulder.visibility +
              leftElbow.visibility +
              leftWrist.visibility) /
          3;
      if (vis > visThresh) active.add('left');
    }
    if (rightShoulder != null && rightElbow != null && rightWrist != null) {
      final vis =
          (rightShoulder.visibility +
              rightElbow.visibility +
              rightWrist.visibility) /
          3;
      if (vis > visThresh) active.add('right');
    }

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
