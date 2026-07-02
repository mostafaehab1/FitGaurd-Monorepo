import '../models/pose_landmark.dart';

/// Base class for exercise form checking
/// Implements the state machine: s1 (start) -> s2 (moving) -> s3 (peak) -> s1
/// Ported from AI/exercises/base_exercise.py
abstract class FormEngine {
  // State machine
  String currentState = 's1';
  String prevState = 's1';
  List<String> stateSeq = [];

  // Rep counting
  int reps = 0;
  int improperReps = 0;

  // Posture tracking
  bool incorrectPosture = false;

  // Feedback display
  Map<int, bool> displayText = {};
  Map<int, String> displayDetails = {};

  // Configuration
  late ExerciseThresholds thresholds;

  FormEngine({required this.thresholds});

  /// Add a frame for processing
  /// Called once per camera frame with detected landmarks
  void addFrame(Pose pose, double frameWidth, double frameHeight) {
    // Calculate angles and features for this frame
    calculateAngles(pose, frameWidth, frameHeight);

    // Check form for violations
    checkForm();

    // Get current state
    final newState = getState();
    prevState = currentState;
    currentState = newState;

    // Update state sequence
    updateStateSequence(newState);

    // Handle state transitions for rep counting
    _processStateTransition(newState);
  }

  /// Calculate joint angles for the current frame
  void calculateAngles(Pose pose, double frameWidth, double frameHeight);

  /// Determine current rep state (s1, s2, or s3)
  String getState();

  /// Check for form violations and set incorrectPosture flag
  void checkForm();

  /// Get live feedback (list of feedback messages)
  List<String> getFeedback() {
    final feedback = <String>[];
    displayText.forEach((key, value) {
      if (value) {
        feedback.add(displayDetails[key] ?? getFeedbackText(key));
      }
    });
    return feedback;
  }

  /// Clear only transient on-screen feedback for the current frame. Rep counts,
  /// mistakes and state-machine progress are intentionally preserved.
  void clearFrameFeedback() {
    for (final key in displayText.keys.toList()) {
      displayText[key] = false;
    }
    displayDetails.clear();
  }

  /// Get feedback text for display key (override in subclasses)
  String getFeedbackText(int key) => '';

  /// Finish the exercise session and return final results
  FormResult finish() {
    return FormResult(
      correctReps: reps,
      wrongReps: improperReps,
      mistakes: compileMistakes(),
    );
  }

  /// Compile all mistakes encountered during the session
  /// Override in subclasses to track specific mistakes
  List<Mistake> compileMistakes() {
    return [];
  }

  // ========== Private Methods ==========

  /// Update the state sequence tracking
  /// Follows specific rules to avoid duplicates
  void updateStateSequence(String state) {
    if (state == 's2') {
      if ((!stateSeq.contains('s3') && !stateSeq.contains('s2')) ||
          (stateSeq.contains('s3') &&
              stateSeq.where((s) => s == 's2').length == 1)) {
        stateSeq.add(state);
      }
    } else if (state == 's3') {
      if (!stateSeq.contains(state) && stateSeq.contains('s2')) {
        stateSeq.add(state);
      }
    }
  }

  /// Handle state transitions for rep counting
  void _processStateTransition(String state) {
    if (state == 's1' && prevState != 's1') {
      // Transitioning back to start position
      _handleRepCompletion();
      // Reset for next rep
      incorrectPosture = false;
      stateSeq.clear();
    }
  }

  /// Called when a complete rep cycle is detected (s1 -> s2 -> s3 -> s1)
  void _handleRepCompletion() {
    // Check if we completed a full cycle
    if (stateSeq.contains('s2') && stateSeq.contains('s3')) {
      if (!incorrectPosture) {
        reps++;
      } else {
        improperReps++;
      }
    }
  }
}
