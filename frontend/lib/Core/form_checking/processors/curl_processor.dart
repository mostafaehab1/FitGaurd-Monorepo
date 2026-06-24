import '../models/pose_landmark.dart';
import '../engines/form_engine.dart';
import '../utils/form_math.dart';

/// Curl form checker (Bicep & Hammer Curl)
/// Detects: elbow_drift
class CurlProcessor extends FormEngine {
  // Angles and measurements
  Map<String, double> angles = {};
  Map<String, double> elbowDrift = {};
  List<String> activeLimbs = [];

  // Tracking state
  Map<String, bool> hasPeaked = {'left': false, 'right': false};
  Map<String, int> subReps = {'left': 0, 'right': 0};
  Map<String, String> limbStates = {'left': 's1', 'right': 's1'};
  Map<String, double> minAngles = {'left': 180.0, 'right': 180.0};
  bool hasSeenStartPosition = false;

  // Mistake tracking
  Map<String, int> mistakeCounts = {};
  final Map<String, int> _driftViolationFrames = {'left': 0, 'right': 0};
  final Set<String> _repMistakes = {};
  static const int _minimumViolationFrames = 3;
  final int intentBuffer = 10;

  CurlProcessor({required super.thresholds}) {
    displayText = {0: false, 1: false};
  }

  @override
  void calculateAngles(Pose pose, double frameWidth, double frameHeight) {
    activeLimbs = _getActiveLimbs(pose);
    final nextDrift = <String, double>{};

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

      // The backend threshold is an angle away from a vertical upper arm.
      // Using pixels made the result depend on camera resolution and distance.
      final rawDrift = FormMath.getVerticalAngle(
        features.shoulder,
        features.elbow,
      );
      final previousDrift = elbowDrift[side];
      nextDrift[side] = previousDrift == null
          ? rawDrift
          : (0.45 * rawDrift) + (0.55 * previousDrift);
    }
    elbowDrift = nextDrift;
  }

  @override
  void checkForm() {
    final maxDrift = thresholds.getDouble('error_elbow_drift');
    var hasCurrentDrift = false;

    for (final side in activeLimbs) {
      final drift = elbowDrift[side];
      if (drift != null && drift > maxDrift) {
        hasCurrentDrift = true;
        _driftViolationFrames[side] = (_driftViolationFrames[side] ?? 0) + 1;
        if (_driftViolationFrames[side]! >= _minimumViolationFrames) {
          incorrectPosture = true;
          _repMistakes.add('elbow_drift');
        }
      } else {
        _driftViolationFrames[side] = 0;
      }
    }
    displayText[0] = hasCurrentDrift;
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
    displayText[1] = false;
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
      displayText[1] = true;
      _repMistakes.clear();
    }

    if (registeredErrorRep) {
      improperReps += 1;
      for (final mistake in _repMistakes) {
        mistakeCounts[mistake] = (mistakeCounts[mistake] ?? 0) + 1;
      }
      _repMistakes.clear();
    }

    if (activeLimbs.every((side) => limbStates[side] == 's1')) {
      incorrectPosture = false;
      for (final side in _driftViolationFrames.keys) {
        _driftViolationFrames[side] = 0;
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

    if (leftShoulder == null ||
        leftElbow == null ||
        leftWrist == null ||
        rightShoulder == null ||
        rightElbow == null ||
        rightWrist == null) {
      return [];
    }

    final leftVisibility =
        (leftShoulder.visibility +
            leftElbow.visibility +
            leftWrist.visibility) /
        3;
    final rightVisibility =
        (rightShoulder.visibility +
            rightElbow.visibility +
            rightWrist.visibility) /
        3;
    final active = <String>[];
    if (leftVisibility > visThresh) active.add('left');
    if (rightVisibility > visThresh) active.add('right');

    return active;
  }

  String _getLimbState(double angle) {
    final downAngle = thresholds.getDouble('down_angle');
    final upAngle = thresholds.getDouble('up_angle');

    if (angle >= downAngle) {
      return 's1'; // Arms down
    } else if (angle <= upAngle) {
      return 's3'; // Arms up
    } else {
      return 's2'; // Moving
    }
  }

  @override
  String getFeedbackText(int key) {
    switch (key) {
      case 0:
        return "KEEP ELBOWS PINNED";
      case 1:
        return "GOOD REP";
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
