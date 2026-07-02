import 'dart:async';
import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'models/pose_landmark.dart';
import 'services/pose_detector_service.dart';
import 'engines/form_engine.dart';
import 'engines/form_engine_factory.dart';

/// Main API for form checking
///
/// Usage:
/// ```
/// final manager = FormCheckingManager();
/// await manager.initialize();
/// await manager.start('bodyweight_squat');
/// // Feed camera frames...
/// final result = await manager.finish();
/// ```
class FormCheckingManager {
  late PoseDetectorService _poseDetector;
  FormEngine? _currentEngine;
  String? _currentTrackedKey;
  bool _isInitialized = false;
  bool _bodyFramingLocked = false;
  Pose? _lastPose;

  FormCheckingManager();

  /// The most recently detected pose (null when the last frame had no body).
  /// Exposed so the UI can draw a landmark/skeleton overlay.
  Pose? get lastPose => _lastPose;

  /// Initialize the form checking system
  /// Must be called before using any other methods
  Future<void> initialize() async {
    if (_isInitialized) return;

    _poseDetector = PoseDetectorService();
    await _poseDetector.initialize();
    _isInitialized = true;
  }

  /// Start a form checking session for a specific exercise
  ///
  /// Parameters:
  ///   - trackedKey: The exercise identifier (e.g., 'bodyweight_squat')
  ///   - thresholds: Optional thresholds config (if not provided, uses defaults)
  ///
  /// Returns true if successful, false if exercise not supported
  Future<bool> start(
    String trackedKey, {
    Map<String, dynamic>? thresholds,
  }) async {
    if (!_isInitialized) {
      throw Exception(
        'FormCheckingManager not initialized. Call initialize() first.',
      );
    }

    if (!FormEngineFactory.isTracked(trackedKey)) {
      if (kDebugMode) debugPrint('Exercise not tracked: $trackedKey');
      return false;
    }

    _lastPose = null;
    _bodyFramingLocked = false;

    // Create thresholds object
    final thresholdConfig = ExerciseThresholds(
      data: thresholds ?? _getDefaultThresholds(trackedKey),
    );

    // Create the appropriate engine for this exercise
    _currentEngine = FormEngineFactory.createEngine(
      trackedKey,
      thresholdConfig,
    );

    if (_currentEngine == null) {
      return false;
    }

    _currentTrackedKey = trackedKey;
    return true;
  }

  /// Process a camera frame and update form checking
  /// Call this for each frame from the camera
  Future<void> processFrame(
    CameraImage image,
    double frameWidth,
    double frameHeight, {
    required int rotationDegrees,
  }) async {
    if (!_isInitialized || _currentEngine == null) {
      return;
    }

    // Detect pose from camera frame
    final pose = await _poseDetector.detectPoseFromCameraImage(
      image,
      rotationDegrees: rotationDegrees,
    );

    // Keep the latest pose (including null) so the overlay reflects the
    // current detection state — "found you" vs. "searching".
    if (!_isPoseReadyForCurrentExercise(pose)) {
      // Do not expose partial detections to the UI. This keeps the overlay
      // blank and prevents rep counting until the required body landmarks are
      // clearly inside the camera.
      _lastPose = null;
      _currentEngine!.clearFrameFeedback();
      return;
    }

    _lastPose = pose;

    // Add frame to the form engine
    _currentEngine!.addFrame(pose!, frameWidth, frameHeight);
  }

  /// Feed an already-detected pose into the current engine. Used by the
  /// file/video pipeline (the live camera path uses [processFrame]).
  void addPose(Pose pose, double frameWidth, double frameHeight) {
    if (!_isInitialized || _currentEngine == null) return;
    if (!_isPoseReadyForCurrentExercise(pose)) {
      _lastPose = null;
      _currentEngine!.clearFrameFeedback();
      return;
    }
    _lastPose = pose;
    _currentEngine!.addFrame(pose, frameWidth, frameHeight);
  }

  /// Get live feedback for the current session
  /// Returns a list of feedback messages to display to the user
  List<String> getLiveFeedback() {
    if (_currentEngine == null) {
      return [];
    }

    return _currentEngine!.getFeedback();
  }

  /// Get current rep count
  int getCurrentReps() {
    return _currentEngine?.reps ?? 0;
  }

  /// Get current error count
  int getCurrentErrors() {
    return _currentEngine?.improperReps ?? 0;
  }

  /// Finish the current session and get results
  /// Returns FormResult with correctReps, wrongReps, and mistakes
  FormResult finish() {
    if (_currentEngine == null) {
      return FormResult(correctReps: 0, wrongReps: 0, mistakes: []);
    }

    final result = _currentEngine!.finish();
    _currentEngine = null;
    _currentTrackedKey = null;
    _bodyFramingLocked = false;

    return result;
  }

  /// Cancel the current session without submitting results
  void cancel() {
    _currentEngine = null;
    _currentTrackedKey = null;
    _bodyFramingLocked = false;
    _lastPose = null;
  }

  /// Get session metadata
  SessionMetadata? getSessionMetadata() {
    if (_currentEngine == null || _currentTrackedKey == null) {
      return null;
    }

    return SessionMetadata(
      trackedKey: _currentTrackedKey!,
      correctReps: _currentEngine!.reps,
      wrongReps: _currentEngine!.improperReps,
      supportedMistakes: FormEngineFactory.getSupportedMistakes(
        _currentTrackedKey!,
      ),
    );
  }

  /// Dispose resources
  Future<void> dispose() async {
    if (_isInitialized) {
      await _poseDetector.dispose();
      _isInitialized = false;
    }
  }

  // ========== Private Methods ==========

  bool _isPoseReadyForCurrentExercise(Pose? pose) {
    if (pose == null || !pose.hasFullBodyVisible()) {
      _bodyFramingLocked = false;
      return false;
    }
    if (!_bodyFramingLocked) {
      if (_requiresStandingGate(_currentTrackedKey) &&
          !pose.isStandingUpright()) {
        return false;
      }
      _bodyFramingLocked = true;
    }
    return true;
  }

  bool _requiresStandingGate(String? trackedKey) {
    switch (trackedKey) {
      case 'bicep_curl':
      case 'hammer_curl':
      case 'bodyweight_squat':
      case 'deadlift':
      case 'kettlebell_swing':
      case 'lunge':
        return true;
      default:
        return false;
    }
  }

  /// Get default thresholds for an exercise
  /// These should match exercise_config.py
  Map<String, dynamic> _getDefaultThresholds(String trackedKey) {
    const defaults = {
      'bicep_curl': {
        'down_angle': 120.0,
        'up_angle': 90.0,
        'error_elbow_drift': 40.0,
      },
      'hammer_curl': {
        'down_angle': 130.0,
        'up_angle': 80.0,
        'error_elbow_drift': 35.0,
      },
      'deadlift': {
        'start_angle': 160.0,
        'depth_angle': 110.0,
        'max_torso_lean': 85.0,
      },
      'kettlebell_swing': {
        'start_angle': 160.0,
        'depth_angle': 120.0,
        'max_torso_lean': 85.0,
      },
      'bodyweight_squat': {
        'start_angle': 150.0,
        'depth_angle': 75.0,
        'error_back_lean': 50.0,
        'error_knee_valgus': 0.85,
      },
      'leg_press_machine': {
        'start_angle': 170.0,
        'depth_angle': 90.0,
        'error_back_lean': 999.0,
        'machine_mode': true,
      },
      'lunge': {'start_angle': 165.0, 'depth_angle': 85.0, 'lean_thresh': 45.0},
      'pushup': {
        'start_angle': 160.0,
        'bottom_angle': 80.0,
        'error_hip_sag': 160.0,
      },
      'chest_press_machine': {
        'start_angle': 150.0,
        'bottom_angle': 80.0,
        'error_hip_sag': 0.0,
        'machine_mode': true,
      },
      'lat_pulldown': {
        'contracted_angle': 50.0,
        'extended_angle': 150.0,
        'max_lean': 30.0,
      },
      'seated_row': {
        'contracted_angle': 70.0,
        'extended_angle': 160.0,
        'max_lean': 20.0,
      },
      'plank': {'target_angle': 180.0, 'tolerance': 30.0},
      'wall_sit': {'target_angle': 90.0, 'tolerance': 15.0},
    };

    return defaults[trackedKey] ?? {};
  }
}

/// Metadata about the current session
class SessionMetadata {
  final String trackedKey;
  final int correctReps;
  final int wrongReps;
  final List<String> supportedMistakes;

  SessionMetadata({
    required this.trackedKey,
    required this.correctReps,
    required this.wrongReps,
    required this.supportedMistakes,
  });
}
