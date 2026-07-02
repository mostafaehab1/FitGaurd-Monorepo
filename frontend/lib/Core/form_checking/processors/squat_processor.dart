import '../models/pose_landmark.dart';
import '../engines/form_engine.dart';
import '../utils/form_math.dart';

/// Squat form checker
/// Detects: knee_valgus, back_lean, insufficient_depth
class SquatProcessor extends FormEngine {
  // Angles and measurements
  Map<String, double> angles = {};
  Map<String, double> leans = {};
  List<String> activeLimbs = [];
  bool isBilateral = false;

  // Tracking state per limb
  Map<String, bool> hasPeaked = {'left': false, 'right': false};
  Map<String, int> subReps = {'left': 0, 'right': 0};
  Map<String, String> limbStates = {'left': 's1', 'right': 's1'};
  Map<String, double> minAngles = {'left': 180.0, 'right': 180.0};
  bool hasSeenStartPosition = false;
  String? _trackingSide;
  bool _bothLegsVisible = false;

  // Knee and ankle distances for valgus detection
  double kneDistX = 0;
  double ankleDistX = 0;

  // Mistake tracking
  Map<String, int> mistakeCounts = {};
  final Map<String, int> _violationFrames = {'knee_valgus': 0, 'back_lean': 0};
  final Set<String> _repMistakes = {};
  static const int _minimumViolationFrames = 3;
  final int intentBuffer = 15;

  SquatProcessor({required super.thresholds}) {
    displayText = {0: false, 1: false, 2: false, 4: false};
  }

  @override
  void calculateAngles(Pose pose, double frameWidth, double frameHeight) {
    activeLimbs = _getActiveLimbs(pose);
    isBilateral = _bothLegsVisible;
    leans = {};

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
        // Apply exponential moving average filter
        angles[side] = (0.4 * rawAngle) + (0.6 * angles[side]!);
      } else {
        angles[side] = rawAngle;
      }

      // Calculate torso lean (vertical angle at hip)
      leans[side] = FormMath.getVerticalAngle(features.hip, features.shoulder);
    }

    // For bilateral (two legs visible), check knee valgus
    if (isBilateral) {
      final leftKnee = pose[Pose.LEFT_KNEE];
      final rightKnee = pose[Pose.RIGHT_KNEE];
      final leftAnkle = pose[Pose.LEFT_ANKLE];
      final rightAnkle = pose[Pose.RIGHT_ANKLE];

      if (leftKnee != null &&
          rightKnee != null &&
          leftAnkle != null &&
          rightAnkle != null) {
        final lKneeX = leftKnee.x * frameWidth;
        final rKneeX = rightKnee.x * frameWidth;
        final lAnkleX = leftAnkle.x * frameWidth;
        final rAnkleX = rightAnkle.x * frameWidth;

        kneDistX = (lKneeX - rKneeX).abs();
        ankleDistX = (lAnkleX - rAnkleX).abs();
      }
    }
  }

  @override
  void checkForm() {
    final machineMode = thresholds.contains('machine_mode');
    final valgus =
        !machineMode &&
        isBilateral &&
        ankleDistX > 0 &&
        (kneDistX / ankleDistX) <
            thresholds.getDouble('error_knee_valgus', defaultValue: .75);
    _updateViolation('knee_valgus', valgus, displayKey: 2);

    var backLean = false;
    if (!machineMode) {
      for (final side in activeLimbs) {
        final lean = leans[side];
        if (lean != null &&
            (180 - lean) > thresholds.getDouble('error_back_lean')) {
          backLean = true;
          break;
        }
      }
    }
    _updateViolation('back_lean', backLean, displayKey: 0);
  }

  @override
  String getState() {
    if (activeLimbs.isEmpty) return currentState;
    final angle = angles[activeLimbs[0]];
    return angle == null ? currentState : _getLimbState(angle);
  }

  @override
  void addFrame(Pose pose, double frameWidth, double frameHeight) {
    displayText[0] = false;
    displayText[1] = false;
    displayText[2] = false;
    displayText[4] = false;
    displayDetails.clear();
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

    // Track reps per limb
    bool registeredGoodRep = false;
    bool registeredErrorRep = false;

    for (final side in activeLimbs) {
      final angle = angles[side];
      if (angle == null) continue;

      final previousState = limbStates[side] ?? 's1';
      limbStates[side] = _getLimbState(angle);

      // Track minimum angle when in s2/s3
      if (limbStates[side] == 's2' || limbStates[side] == 's3') {
        if (hasSeenStartPosition) {
          minAngles[side] = minAngles[side]! < angle ? minAngles[side]! : angle;
          if (limbStates[side] == 's3') {
            hasPeaked[side] = true;
            displayText[1] = true;
          }
        }
      } else if (limbStates[side] == 's1') {
        // Back to start position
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
            _repMistakes.add('insufficient_depth');
          }
        }

        minAngles[side] = 180.0;
      }
    }

    // Update rep counters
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

    // Reset incorrect posture when back at start
    if (activeLimbs.every((side) => limbStates[side] == 's1')) {
      incorrectPosture = false;
      for (final key in _violationFrames.keys) {
        _violationFrames[key] = 0;
      }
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

  // ========== Private Methods ==========

  List<String> _getActiveLimbs(Pose pose) {
    const visThresh = 0.55;
    _bothLegsVisible = false;

    final leftHip = pose[Pose.LEFT_HIP];
    final rightHip = pose[Pose.RIGHT_HIP];
    final leftKnee = pose[Pose.LEFT_KNEE];
    final rightKnee = pose[Pose.RIGHT_KNEE];
    final leftAnkle = pose[Pose.LEFT_ANKLE];
    final rightAnkle = pose[Pose.RIGHT_ANKLE];

    if (leftHip == null ||
        rightHip == null ||
        leftKnee == null ||
        rightKnee == null ||
        leftAnkle == null ||
        rightAnkle == null) {
      return [];
    }

    final leftVis =
        (leftHip.visibility + leftKnee.visibility + leftAnkle.visibility) / 3;
    final rightVis =
        (rightHip.visibility + rightKnee.visibility + rightAnkle.visibility) /
        3;

    final leftVisible = leftVis > visThresh;
    final rightVisible = rightVis > visThresh;

    _bothLegsVisible = leftVisible && rightVisible;

    // Keep one side for a complete repetition. Changing sides whenever the
    // confidence fluctuates resets the s1/s2/s3 sequence and loses reps.
    final currentVisibility = _trackingSide == 'left' ? leftVis : rightVis;
    if (_trackingSide != null && currentVisibility > .45) {
      return [_trackingSide!];
    }
    if (!leftVisible && !rightVisible) {
      _trackingSide = null;
      return [];
    }
    _trackingSide = leftVis >= rightVis ? 'left' : 'right';
    return [_trackingSide!];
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
        return "DONT LEAN FORWARD";
      case 1:
        return "GOOD DEPTH";
      case 2:
        return "KNEES CAVING IN";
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
