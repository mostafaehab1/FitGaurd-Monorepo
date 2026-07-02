import '../models/pose_landmark.dart';
import '../engines/form_engine.dart';
import '../utils/form_math.dart';

/// Pull form checker (Lat Pulldown, Seated Row)
/// Detects: excessive_lean
class PullProcessor extends FormEngine {
  // Angles and measurements
  Map<String, double> angles = {};
  Map<String, double> torsoLean = {};
  List<String> activeLimbs = [];

  // Tracking state
  Map<String, bool> hasPeaked = {'left': false, 'right': false};
  Map<String, int> subReps = {'left': 0, 'right': 0};
  Map<String, String> limbStates = {'left': 's1', 'right': 's1'};
  Map<String, double> minAngles = {'left': 180.0, 'right': 180.0};
  bool hasSeenStartPosition = false;

  // Mistake tracking
  Map<String, int> mistakeCounts = {};
  final Map<String, int> _violationFrames = {'excessive_lean': 0};
  final Set<String> _repMistakes = {};
  static const int _minimumViolationFrames = 3;
  final int intentBuffer = 10;

  PullProcessor({required super.thresholds}) {
    displayText = {0: false, 1: false};
  }

  @override
  void calculateAngles(Pose pose, double frameWidth, double frameHeight) {
    activeLimbs = _getActiveLimbs(pose);
    torsoLean = {};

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

      // Calculate torso lean (vertical angle from hip to shoulder)
      torsoLean[side] = FormMath.getVerticalAngle(
        features.hip,
        features.shoulder,
      );
    }
  }

  @override
  void checkForm() {
    final maxLean = thresholds.getDouble('max_lean');
    var hasLean = false;
    var maxLeanDegrees = 0.0;
    for (final side in activeLimbs) {
      final lean = torsoLean[side];
      final leanDegrees = lean == null ? 0.0 : (180 - lean).abs();
      if (leanDegrees > maxLeanDegrees) {
        maxLeanDegrees = leanDegrees;
      }
      if (leanDegrees > maxLean) {
        hasLean = true;
      }
    }
    displayDetails[0] = hasLean
        ? 'TORSO LEAN ${maxLeanDegrees.round()} DEGREES'
        : '';
    _updateViolation('excessive_lean', hasLean, displayKey: 0);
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
    displayText[0] = false;
    displayText[1] = false;
    displayDetails.clear();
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
    final contractedAngle = thresholds.getDouble('contracted_angle');
    final extendedAngle = thresholds.getDouble('extended_angle');

    if (angle >= extendedAngle) {
      return 's1'; // Arms extended
    } else if (angle <= contractedAngle) {
      return 's3'; // Fully contracted
    } else {
      return 's2'; // Moving
    }
  }

  @override
  String getFeedbackText(int key) {
    switch (key) {
      case 0:
        return "KEEP TORSO STABLE";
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
