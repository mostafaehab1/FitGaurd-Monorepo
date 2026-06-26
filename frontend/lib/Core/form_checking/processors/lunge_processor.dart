import '../models/pose_landmark.dart';
import '../engines/form_engine.dart';
import '../utils/form_math.dart';

/// Lunge form checker
/// Detects: front_knee_lean, insufficient_depth
class LungeProcessor extends FormEngine {
  // Angles and measurements
  Map<String, double> angles = {};
  Map<String, double> leans = {};
  Map<String, double> kneeForwardness = {};
  List<String> activeLimbs = [];

  // Tracking state
  Map<String, bool> hasPeaked = {'left': false, 'right': false};
  Map<String, int> subReps = {'left': 0, 'right': 0};
  Map<String, String> limbStates = {'left': 's1', 'right': 's1'};
  Map<String, double> minAngles = {'left': 180.0, 'right': 180.0};
  bool hasSeenStartPosition = false;

  // Mistake tracking
  Map<String, int> mistakeCounts = {};
  final Map<String, int> _violationFrames = {'front_knee_lean': 0};
  final Set<String> _repMistakes = {};
  static const int _minimumViolationFrames = 3;
  final int intentBuffer = 15;

  LungeProcessor({required super.thresholds}) {
    displayText = {0: false, 1: false, 4: false};
  }

  @override
  void calculateAngles(Pose pose, double frameWidth, double frameHeight) {
    activeLimbs = _getActiveLimbs(pose);
    leans = {};
    kneeForwardness = {};

    for (final side in activeLimbs) {
      final features = FormMath.getLandmarkFeatures(
        pose: pose,
        side: side,
        frameWidth: frameWidth,
        frameHeight: frameHeight,
      );

      // Calculate knee angle (hip-ankle-knee)
      final rawAngle = FormMath.findAngle(
        features.hip,
        features.ankle,
        features.knee,
      );
      if (angles.containsKey(side)) {
        angles[side] = (0.4 * rawAngle) + (0.6 * angles[side]!);
      } else {
        angles[side] = rawAngle;
      }

      // Calculate torso lean
      leans[side] = FormMath.getVerticalAngle(features.hip, features.shoulder);

      // Calculate front knee lean (how far forward knee travels vs ankle)
      final kneeX = features.knee.dx;
      final ankleX = features.ankle.dx;
      kneeForwardness[side] = (kneeX - ankleX).abs();
    }
  }

  @override
  void checkForm() {
    final leanThresh = thresholds.getDouble('lean_thresh');
    var hasLean = false;
    for (final side in activeLimbs) {
      final lean = leans[side];
      if (lean != null) {
        final leanDev = 180 - lean;
        if (leanDev > leanThresh) {
          hasLean = true;
          break;
        }
      }
    }
    _updateViolation('front_knee_lean', hasLean, displayKey: 0);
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

    final startThresh = thresholds.getDouble('start_angle');
    final newState = getState();
    prevState = currentState;
    currentState = newState;
    updateStateSequence(newState);

    bool registeredGoodRep = false;
    bool registeredErrorRep = false;

    for (final side in activeLimbs) {
      final angle = angles[side];
      if (angle == null) continue;

      final previousState = limbStates[side] ?? 's1';
      limbStates[side] = _getLimbState(angle);

      if (limbStates[side] == 's2' || limbStates[side] == 's3') {
        minAngles[side] = minAngles[side]! < angle ? minAngles[side]! : angle;
        if (limbStates[side] == 's3') {
          hasPeaked[side] = true;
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
        } else if (previousState == 's2') {
          if (minAngles[side]! < (startThresh - intentBuffer)) {
            displayText[4] = true;
            registeredErrorRep = true;
            mistakeCounts['insufficient_depth'] =
                (mistakeCounts['insufficient_depth'] ?? 0) + 1;
          }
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
    const visThresh = 0.65;

    final leftKnee = pose[Pose.LEFT_KNEE];
    final rightKnee = pose[Pose.RIGHT_KNEE];

    if (leftKnee == null || rightKnee == null) {
      return [];
    }

    final leftVis = leftKnee.visibility;
    final rightVis = rightKnee.visibility;

    if (leftVis < visThresh && rightVis < visThresh) return [];
    return leftVis > rightVis ? ['left'] : ['right'];
  }

  String _getLimbState(double angle) {
    final startThresh = thresholds.getDouble('start_angle');
    final depthThresh = thresholds.getDouble('depth_angle');

    if (angle >= startThresh) {
      return 's1';
    } else if (angle <= depthThresh) {
      return 's3';
    } else {
      return 's2';
    }
  }

  @override
  String getFeedbackText(int key) {
    switch (key) {
      case 0:
        return "STAY UPRIGHT";
      case 1:
        return "GOOD DEPTH";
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
