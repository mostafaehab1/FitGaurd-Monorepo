import 'form_engine.dart';
import '../models/pose_landmark.dart';
import '../processors/squat_processor.dart';
import '../processors/curl_processor.dart';
import '../processors/hinge_processor.dart';
import '../processors/lunge_processor.dart';
import '../processors/press_processor.dart';
import '../processors/pull_processor.dart';
import '../processors/hold_processor.dart';

/// Factory for creating form checking engines for different exercises
class FormEngineFactory {
  /// Create the appropriate FormEngine for a tracked exercise key
  ///
  /// Parameters:
  ///   - trackedKey: The exercise identifier (e.g., 'bodyweight_squat', 'bicep_curl')
  ///   - thresholds: The threshold configuration loaded from backend
  ///
  /// Returns the appropriate FormEngine subclass, or null if exercise not supported
  static FormEngine? createEngine(
    String trackedKey,
    ExerciseThresholds thresholds,
  ) {
    switch (trackedKey) {
      // Squat exercises
      case 'bodyweight_squat':
      case 'leg_press_machine':
        return SquatProcessor(thresholds: thresholds);

      // Curl exercises
      case 'bicep_curl':
      case 'hammer_curl':
        return CurlProcessor(thresholds: thresholds);

      // Hinge exercises
      case 'deadlift':
      case 'kettlebell_swing':
        return HingeProcessor(thresholds: thresholds);

      // Lunge exercises
      case 'lunge':
        return LungeProcessor(thresholds: thresholds);

      // Press exercises
      case 'pushup':
      case 'chest_press_machine':
        return PressProcessor(thresholds: thresholds);

      // Pull exercises
      case 'lat_pulldown':
      case 'seated_row':
        return PullProcessor(thresholds: thresholds);

      // Hold exercises
      case 'plank':
      case 'wall_sit':
        return HoldProcessor(thresholds: thresholds);

      default:
        return null;
    }
  }

  /// Get the processor type for an exercise
  static String? getProcessorType(String trackedKey) {
    const processorMap = {
      'bodyweight_squat': 'squat',
      'leg_press_machine': 'squat',
      'bicep_curl': 'curl',
      'hammer_curl': 'curl',
      'deadlift': 'hinge',
      'kettlebell_swing': 'hinge',
      'lunge': 'lunge',
      'pushup': 'press',
      'chest_press_machine': 'press',
      'lat_pulldown': 'pull',
      'seated_row': 'pull',
      'plank': 'hold',
      'wall_sit': 'hold',
    };

    return processorMap[trackedKey];
  }

  /// Get the allowed mistake keys for an exercise
  static List<String> getSupportedMistakes(String trackedKey) {
    const mistakeMap = {
      'bicep_curl': ['elbow_drift'],
      'hammer_curl': ['elbow_drift'],
      'deadlift': ['back_rounding'],
      'kettlebell_swing': ['back_rounding'],
      'bodyweight_squat': ['knee_valgus', 'back_lean', 'insufficient_depth'],
      'leg_press_machine': ['insufficient_depth'],
      'lunge': ['front_knee_lean', 'insufficient_depth'],
      'pushup': ['hip_sag'],
      'chest_press_machine': ['incomplete_press'],
      'lat_pulldown': ['excessive_lean'],
      'seated_row': ['excessive_lean'],
      'plank': ['body_line_deviation'],
      'wall_sit': ['body_line_deviation'],
    };

    return mistakeMap[trackedKey] ?? [];
  }

  /// Check if an exercise is tracked (has on-device form checking)
  static bool isTracked(String trackedKey) {
    return createEngine(trackedKey, ExerciseThresholds(data: {})) != null;
  }
}
