import 'dart:math';
import 'dart:ui' show Offset;
import '../models/pose_landmark.dart';

/// Math utilities for form checking (ported from AI/utils.py)
class FormMath {
  /// Calculate angle between three points in 2D space
  /// Returns angle in degrees at point B (vertex)
  ///
  /// Matches Python: find_angle(point_a, point_b, vertex)
  static double findAngle(Offset pointA, Offset pointB, Offset vertex) {
    // Convert to radians
    final a =
        (pointA.dx - vertex.dx) * (pointA.dx - vertex.dx) +
        (pointA.dy - vertex.dy) * (pointA.dy - vertex.dy);
    final b =
        (pointB.dx - vertex.dx) * (pointB.dx - vertex.dx) +
        (pointB.dy - vertex.dy) * (pointB.dy - vertex.dy);
    final c =
        (pointA.dx - pointB.dx) * (pointA.dx - pointB.dx) +
        (pointA.dy - pointB.dy) * (pointA.dy - pointB.dy);

    final angleRad = acos(
      ((a + b - c) / (2 * sqrt(a) * sqrt(b))).clamp(-1.0, 1.0),
    );
    final angleDeg = angleRad * 180 / pi;

    return angleDeg;
  }

  /// Extract body landmarks as 2D points for angle calculations
  /// Returns tuple of (shoulder_2d, elbow_2d, wrist_2d, hip_2d, knee_2d, ankle_2d, foot_2d)
  ///
  /// Matches Python: get_landmark_features(landmarks, dict_features, side, w, h)
  static LandmarkFeatures getLandmarkFeatures({
    required Pose pose,
    required String side,
    required double frameWidth,
    required double frameHeight,
  }) {
    // Map of landmark indices for left/right sides
    final leftIndices = {
      'shoulder': Pose.LEFT_SHOULDER,
      'elbow': Pose.LEFT_ELBOW,
      'wrist': Pose.LEFT_WRIST,
      'hip': Pose.LEFT_HIP,
      'knee': Pose.LEFT_KNEE,
      'ankle': Pose.LEFT_ANKLE,
      'foot': Pose.LEFT_FOOT_INDEX,
    };

    final rightIndices = {
      'shoulder': Pose.RIGHT_SHOULDER,
      'elbow': Pose.RIGHT_ELBOW,
      'wrist': Pose.RIGHT_WRIST,
      'hip': Pose.RIGHT_HIP,
      'knee': Pose.RIGHT_KNEE,
      'ankle': Pose.RIGHT_ANKLE,
      'foot': Pose.RIGHT_FOOT_INDEX,
    };

    final indices = side == 'left' ? leftIndices : rightIndices;

    final shoulder = pose[indices['shoulder']!];
    final elbow = pose[indices['elbow']!];
    final wrist = pose[indices['wrist']!];
    final hip = pose[indices['hip']!];
    final knee = pose[indices['knee']!];
    final ankle = pose[indices['ankle']!];
    final foot = pose[indices['foot']!];

    return LandmarkFeatures(
      shoulder: Offset(shoulder!.x * frameWidth, shoulder.y * frameHeight),
      elbow: Offset(elbow!.x * frameWidth, elbow.y * frameHeight),
      wrist: Offset(wrist!.x * frameWidth, wrist.y * frameHeight),
      hip: Offset(hip!.x * frameWidth, hip.y * frameHeight),
      knee: Offset(knee!.x * frameWidth, knee.y * frameHeight),
      ankle: Offset(ankle!.x * frameWidth, ankle.y * frameHeight),
      foot: Offset(foot!.x * frameWidth, foot.y * frameHeight),
    );
  }

  /// Calculate vertical angle (angle to vertical line)
  /// Used for measuring torso lean, body line deviation, etc.
  static double getVerticalAngle(Offset pointA, Offset pointB) {
    // Reference point is directly below pointA (vertical line down)
    final refPoint = Offset(pointA.dx, pointA.dy + 100);
    return findAngle(pointB, refPoint, pointA);
  }

  /// Calculate horizontal distance between two points
  static double horizontalDistance(Offset a, Offset b) {
    return (a.dx - b.dx).abs();
  }

  /// Calculate vertical distance between two points
  static double verticalDistance(Offset a, Offset b) {
    return (a.dy - b.dy).abs();
  }

  /// Calculate Euclidean distance between two points
  static double distance(Offset a, Offset b) {
    return sqrt(pow(a.dx - b.dx, 2) + pow(a.dy - b.dy, 2));
  }
}

/// Container for extracted landmark features
class LandmarkFeatures {
  final Offset shoulder;
  final Offset elbow;
  final Offset wrist;
  final Offset hip;
  final Offset knee;
  final Offset ankle;
  final Offset foot;

  LandmarkFeatures({
    required this.shoulder,
    required this.elbow,
    required this.wrist,
    required this.hip,
    required this.knee,
    required this.ankle,
    required this.foot,
  });
}
