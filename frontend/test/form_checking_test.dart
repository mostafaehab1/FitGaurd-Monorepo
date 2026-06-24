import 'package:flutter_test/flutter_test.dart';
import 'package:fit_guard_app/Core/form_checking/utils/form_math.dart';
import 'package:fit_guard_app/Core/form_checking/models/pose_landmark.dart';

void main() {
  group('FormMath Tests', () {
    test('findAngle calculates correct angle between three points', () {
      // Test case: 90 degree angle (right angle)
      // Vertex at origin, one point on X axis, one on Y axis
      final pointA = Offset(1, 0);
      final pointB = Offset(0, 1);
      final vertex = Offset(0, 0);

      final angle = FormMath.findAngle(pointA, pointB, vertex);

      // Should be approximately 90 degrees
      expect(angle, closeTo(90.0, 0.1));
    });

    test('findAngle handles 180 degree angle', () {
      // Points on a straight line
      final pointA = Offset(0, 0);
      final pointB = Offset(100, 0);
      final vertex = Offset(50, 0); // Middle of line

      final angle = FormMath.findAngle(pointA, pointB, vertex);

      expect(angle, closeTo(180.0, 0.1));
    });

    test('findAngle with positive coordinates', () {
      // Vertical angle at knee (hip, ankle, knee)
      // Simulating a person squatting
      final hip = Offset(100, 100);
      final ankle = Offset(100, 300);
      final knee = Offset(100, 150);

      final angle = FormMath.findAngle(hip, ankle, knee);

      // Should be 180 (straight line)
      expect(angle, closeTo(180.0, 0.1));
    });

    test('horizontalDistance calculates distance on X axis', () {
      final a = Offset(0, 50);
      final b = Offset(100, 50);

      final distance = FormMath.horizontalDistance(a, b);

      expect(distance, 100.0);
    });

    test('verticalDistance calculates distance on Y axis', () {
      final a = Offset(50, 0);
      final b = Offset(50, 100);

      final distance = FormMath.verticalDistance(a, b);

      expect(distance, 100.0);
    });

    test('distance calculates Euclidean distance', () {
      final a = Offset(0, 0);
      final b = Offset(3, 4);

      final distance = FormMath.distance(a, b);

      // 3-4-5 triangle
      expect(distance, closeTo(5.0, 0.1));
    });

    test('getVerticalAngle measures angle to vertical', () {
      // Point A at top, point B below and to the side
      final pointA = Offset(100, 100);
      final pointB = Offset(200, 100); // Same Y, so completely horizontal

      final angle = FormMath.getVerticalAngle(pointA, pointB);

      // Should be 90 degrees (perpendicular to vertical)
      expect(angle, closeTo(90.0, 1.0));
    });
  });

  group('PoseLandmark Tests', () {
    test('PoseLandmark creates correctly', () {
      final landmark = PoseLandmark(
        x: 0.5,
        y: 0.5,
        z: 0.0,
        visibility: 0.95,
        type: 0,
      );

      expect(landmark.x, 0.5);
      expect(landmark.y, 0.5);
      expect(landmark.visibility, 0.95);
    });
  });

  group('Pose Tests', () {
    test('Pose indexing works correctly', () {
      final landmarks = List.generate(
        33,
        (i) => PoseLandmark(
          x: i * 0.01,
          y: i * 0.01,
          z: 0.0,
          visibility: 0.9,
          type: i,
        ),
      );

      final pose = Pose(landmarks: landmarks);

      expect(pose[0]?.x, 0.0);
      expect(pose[11]?.x, 0.11);
      expect(pose[32]?.x, 0.32);
      expect(pose[33], isNull);
    });

    test('Pose constants are correct', () {
      expect(Pose.NOSE, 0);
      expect(Pose.LEFT_SHOULDER, 11);
      expect(Pose.LEFT_KNEE, 25);
      expect(Pose.LEFT_ANKLE, 27);
    });
  });

  group('Mistake Tests', () {
    test('Mistake creation and increment', () {
      final mistake = Mistake(categoryKey: 'knee_valgus');

      expect(mistake.categoryKey, 'knee_valgus');
      expect(mistake.count, 1);

      mistake.count += 1;
      expect(mistake.count, 2);
    });
  });

  group('FormResult Tests', () {
    test('FormResult calculates total reps', () {
      final result = FormResult(
        correctReps: 8,
        wrongReps: 2,
        mistakes: [Mistake(categoryKey: 'knee_valgus', count: 2)],
      );

      expect(result.totalReps, 10);
      expect(result.correctReps, 8);
      expect(result.wrongReps, 2);
    });

    test('FormResult toJson works correctly', () {
      final result = FormResult(
        correctReps: 5,
        wrongReps: 2,
        mistakes: [
          Mistake(categoryKey: 'back_lean', count: 1),
          Mistake(categoryKey: 'insufficient_depth', count: 1),
        ],
      );

      final json = result.toJson();

      expect(json['correctReps'], 5);
      expect(json['wrongReps'], 2);
      expect(json['mistakes'], isNotEmpty);
      expect(json['mistakes'][0]['categoryKey'], 'back_lean');
      expect(json['mistakes'][0]['count'], 1);
    });
  });
}
