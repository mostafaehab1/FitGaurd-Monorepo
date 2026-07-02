// ignore_for_file: constant_identifier_names

/// Represents a single body landmark detected by MediaPipe Pose (33 landmarks total)
/// Landmark indices match MediaPipe's standard numbering
class PoseLandmark {
  final double x;
  final double y;
  final double z;
  final double visibility;
  final int type;

  PoseLandmark({
    required this.x,
    required this.y,
    required this.z,
    required this.visibility,
    required this.type,
  });

  /// Create from google_mlkit_pose_detection Landmark
  factory PoseLandmark.fromMlkit(
    dynamic mlkitLandmark, {
    required int type,
    required double sourceWidth,
    required double sourceHeight,
  }) {
    final x = (mlkitLandmark.x as num).toDouble();
    final y = (mlkitLandmark.y as num).toDouble();
    return PoseLandmark(
      // ML Kit returns pixel coordinates. The form engines use normalized
      // coordinates and scale them exactly once for the current frame.
      x: sourceWidth > 0 ? x / sourceWidth : x,
      y: sourceHeight > 0 ? y / sourceHeight : y,
      z: (mlkitLandmark.z as num).toDouble(),
      visibility: (mlkitLandmark.likelihood as num).toDouble(),
      type: type,
    );
  }

  @override
  String toString() =>
      'PoseLandmark(x: $x, y: $y, z: $z, visibility: $visibility)';
}

/// Container for all 33 body landmarks from a single frame
class Pose {
  final List<PoseLandmark> landmarks;

  Pose({required this.landmarks});

  static const List<int> fullBodyLandmarkIndices = [
    LEFT_SHOULDER,
    RIGHT_SHOULDER,
    LEFT_ELBOW,
    RIGHT_ELBOW,
    LEFT_WRIST,
    RIGHT_WRIST,
    LEFT_HIP,
    RIGHT_HIP,
    LEFT_KNEE,
    RIGHT_KNEE,
    LEFT_ANKLE,
    RIGHT_ANKLE,
    LEFT_FOOT_INDEX,
    RIGHT_FOOT_INDEX,
  ];

  /// Get landmark at index (0-32)
  PoseLandmark? operator [](int index) {
    if (index >= 0 && index < landmarks.length) {
      return landmarks[index];
    }
    return null;
  }

  bool hasFullBodyVisible({
    double minVisibility = 0.55,
    double edgeTolerance = 0.03,
  }) {
    for (final index in fullBodyLandmarkIndices) {
      final landmark = this[index];
      if (landmark == null || landmark.visibility < minVisibility) {
        return false;
      }
      if (landmark.x < -edgeTolerance ||
          landmark.x > 1 + edgeTolerance ||
          landmark.y < -edgeTolerance ||
          landmark.y > 1 + edgeTolerance) {
        return false;
      }
    }
    return true;
  }

  bool isStandingUpright({double minVisibility = 0.55}) {
    if (!hasFullBodyVisible(minVisibility: minVisibility)) return false;

    final shoulderY = _averageY(LEFT_SHOULDER, RIGHT_SHOULDER);
    final hipY = _averageY(LEFT_HIP, RIGHT_HIP);
    final kneeY = _averageY(LEFT_KNEE, RIGHT_KNEE);
    final ankleY = _averageY(LEFT_ANKLE, RIGHT_ANKLE);
    final footY = _averageY(LEFT_FOOT_INDEX, RIGHT_FOOT_INDEX);
    if (shoulderY == null ||
        hipY == null ||
        kneeY == null ||
        ankleY == null ||
        footY == null) {
      return false;
    }

    final verticalSpan = footY - shoulderY;
    final upperBodyStacked = shoulderY + 0.08 < hipY;
    final legsStacked = hipY + 0.06 < kneeY && kneeY + 0.04 < ankleY;
    return verticalSpan >= 0.45 && upperBodyStacked && legsStacked;
  }

  double? _averageY(int first, int second) {
    final a = this[first];
    final b = this[second];
    if (a == null || b == null) return null;
    return (a.y + b.y) / 2;
  }

  /// Create from google_mlkit_pose_detection Pose
  factory Pose.fromMlkit(
    dynamic mlkitPose, {
    required double sourceWidth,
    required double sourceHeight,
  }) {
    final dynamic rawLandmarks = mlkitPose.landmarks;
    if (rawLandmarks is Map) {
      final entries = rawLandmarks.entries.toList()
        ..sort((a, b) => _typeIndex(a.key).compareTo(_typeIndex(b.key)));
      return Pose(
        landmarks: entries
            .map(
              (entry) => PoseLandmark.fromMlkit(
                entry.value,
                type: _typeIndex(entry.key),
                sourceWidth: sourceWidth,
                sourceHeight: sourceHeight,
              ),
            )
            .toList(),
      );
    }
    if (rawLandmarks is Iterable) {
      final landmarks = rawLandmarks.toList();
      return Pose(
        landmarks: List.generate(
          landmarks.length,
          (index) => PoseLandmark.fromMlkit(
            landmarks[index],
            type: index,
            sourceWidth: sourceWidth,
            sourceHeight: sourceHeight,
          ),
        ),
      );
    }
    throw StateError('ML Kit returned an invalid landmark collection.');
  }

  static int _typeIndex(dynamic type) {
    if (type is int) return type;
    final dynamic index = type.index;
    if (index is int) return index;
    throw StateError('ML Kit returned an invalid landmark type.');
  }

  /// Standard MediaPipe landmark indices
  static const int NOSE = 0;
  static const int LEFT_SHOULDER = 11;
  static const int RIGHT_SHOULDER = 12;
  static const int LEFT_ELBOW = 13;
  static const int RIGHT_ELBOW = 14;
  static const int LEFT_WRIST = 15;
  static const int RIGHT_WRIST = 16;
  static const int LEFT_HIP = 23;
  static const int RIGHT_HIP = 24;
  static const int LEFT_KNEE = 25;
  static const int RIGHT_KNEE = 26;
  static const int LEFT_ANKLE = 27;
  static const int RIGHT_ANKLE = 28;
  static const int LEFT_FOOT_INDEX = 31;
  static const int RIGHT_FOOT_INDEX = 32;
}

/// Mistake category with count
class Mistake {
  final String categoryKey;
  int count;

  Mistake({required this.categoryKey, this.count = 1});

  @override
  String toString() => 'Mistake($categoryKey: $count)';
}

/// Final result from form checking a session
class FormResult {
  final int correctReps;
  final int wrongReps;
  final List<Mistake> mistakes;

  FormResult({
    required this.correctReps,
    required this.wrongReps,
    required this.mistakes,
  });

  /// Total reps completed
  int get totalReps => correctReps + wrongReps;

  /// Convert to JSON for backend submission
  Map<String, dynamic> toJson() {
    return {
      'correctReps': correctReps,
      'wrongReps': wrongReps,
      'mistakes': mistakes
          .map((m) => {'categoryKey': m.categoryKey, 'count': m.count})
          .toList(),
    };
  }

  @override
  String toString() =>
      'FormResult(correct: $correctReps, wrong: $wrongReps, mistakes: ${mistakes.length})';
}

/// Threshold configuration for an exercise (loaded from backend)
class ExerciseThresholds {
  final Map<String, dynamic> data;

  ExerciseThresholds({required this.data});

  /// Get threshold value by key
  dynamic operator [](String key) => data[key];

  /// Check if threshold exists
  bool contains(String key) => data.containsKey(key);

  /// Get as double with default
  double getDouble(String key, {double defaultValue = 0.0}) {
    final val = data[key];
    if (val is double) return val;
    if (val is int) return val.toDouble();
    return defaultValue;
  }

  /// Get as int with default
  int getInt(String key, {int defaultValue = 0}) {
    final val = data[key];
    if (val is int) return val;
    if (val is double) return val.toInt();
    return defaultValue;
  }

  @override
  String toString() => 'ExerciseThresholds($data)';
}
