// Comprehensive validation of the Form Checking System implementation.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:fit_guard_app/Core/form_checking.dart';

void main() {
  group('FormCheckingManager - Main API', () {
    test('FormCheckingManager initializes correctly', () async {
      final manager = FormCheckingManager();
      expect(manager, isNotNull);
    });

    test('All 13 exercises are supported by factory', () {
      const exercises = [
        'bodyweight_squat',
        'leg_press_machine',
        'bicep_curl',
        'hammer_curl',
        'deadlift',
        'kettlebell_swing',
        'lunge',
        'pushup',
        'chest_press_machine',
        'lat_pulldown',
        'seated_row',
        'plank',
        'wall_sit',
      ];

      for (final exercise in exercises) {
        expect(
          FormEngineFactory.isTracked(exercise),
          true,
          reason: '$exercise should be tracked',
        );
      }
    });

    test('Factory creates correct processor for each exercise', () {
      final config = ExerciseThresholds(data: {});

      // Squat
      expect(
        FormEngineFactory.createEngine('bodyweight_squat', config),
        isA<SquatProcessor>(),
      );
      expect(
        FormEngineFactory.createEngine('leg_press_machine', config),
        isA<SquatProcessor>(),
      );

      // Curl
      expect(
        FormEngineFactory.createEngine('bicep_curl', config),
        isA<CurlProcessor>(),
      );
      expect(
        FormEngineFactory.createEngine('hammer_curl', config),
        isA<CurlProcessor>(),
      );

      // Hinge
      expect(
        FormEngineFactory.createEngine('deadlift', config),
        isA<HingeProcessor>(),
      );
      expect(
        FormEngineFactory.createEngine('kettlebell_swing', config),
        isA<HingeProcessor>(),
      );

      // Lunge
      expect(
        FormEngineFactory.createEngine('lunge', config),
        isA<LungeProcessor>(),
      );

      // Press
      expect(
        FormEngineFactory.createEngine('pushup', config),
        isA<PressProcessor>(),
      );
      expect(
        FormEngineFactory.createEngine('chest_press_machine', config),
        isA<PressProcessor>(),
      );

      // Pull
      expect(
        FormEngineFactory.createEngine('lat_pulldown', config),
        isA<PullProcessor>(),
      );
      expect(
        FormEngineFactory.createEngine('seated_row', config),
        isA<PullProcessor>(),
      );

      // Hold
      expect(
        FormEngineFactory.createEngine('plank', config),
        isA<HoldProcessor>(),
      );
      expect(
        FormEngineFactory.createEngine('wall_sit', config),
        isA<HoldProcessor>(),
      );
    });
  });

  group('Supported Mistakes - Vocabulary Validation', () {
    test('Squat exercises have correct supported mistakes', () {
      final squat = FormEngineFactory.getSupportedMistakes('bodyweight_squat');
      expect(
        squat,
        containsAll(['knee_valgus', 'back_lean', 'insufficient_depth']),
      );

      final legPress = FormEngineFactory.getSupportedMistakes(
        'leg_press_machine',
      );
      expect(legPress, equals(['insufficient_depth']));
    });

    test('Curl exercises have correct supported mistakes', () {
      final bicepCurl = FormEngineFactory.getSupportedMistakes('bicep_curl');
      expect(bicepCurl, equals(['elbow_drift']));

      final hammerCurl = FormEngineFactory.getSupportedMistakes('hammer_curl');
      expect(hammerCurl, equals(['elbow_drift']));
    });

    test('Hinge exercises have correct supported mistakes', () {
      final deadlift = FormEngineFactory.getSupportedMistakes('deadlift');
      expect(deadlift, equals(['back_rounding']));

      final kettlebell = FormEngineFactory.getSupportedMistakes(
        'kettlebell_swing',
      );
      expect(kettlebell, equals(['back_rounding']));
    });

    test('Lunge has correct supported mistakes', () {
      final lunge = FormEngineFactory.getSupportedMistakes('lunge');
      expect(lunge, containsAll(['front_knee_lean', 'insufficient_depth']));
    });

    test('Press exercises have correct supported mistakes', () {
      final pushup = FormEngineFactory.getSupportedMistakes('pushup');
      expect(pushup, equals(['hip_sag']));

      final chestPress = FormEngineFactory.getSupportedMistakes(
        'chest_press_machine',
      );
      expect(chestPress, equals(['incomplete_press']));
    });

    test('Pull exercises have correct supported mistakes', () {
      final latPull = FormEngineFactory.getSupportedMistakes('lat_pulldown');
      expect(latPull, equals(['excessive_lean']));

      final row = FormEngineFactory.getSupportedMistakes('seated_row');
      expect(row, equals(['excessive_lean']));
    });

    test('Hold exercises have correct supported mistakes', () {
      final plank = FormEngineFactory.getSupportedMistakes('plank');
      expect(plank, equals(['body_line_deviation']));

      final wallSit = FormEngineFactory.getSupportedMistakes('wall_sit');
      expect(wallSit, equals(['body_line_deviation']));
    });
  });

  group('FormEngine Base Class - State Machine', () {
    test('FormEngine initializes with correct default state', () {
      final config = ExerciseThresholds(
        data: {
          'start_angle': 150.0,
          'depth_angle': 75.0,
          'error_back_lean': 50.0,
          'error_knee_valgus': 0.85,
        },
      );

      final engine = SquatProcessor(thresholds: config);
      expect(engine.currentState, 's1');
      expect(engine.reps, 0);
      expect(engine.improperReps, 0);
    });

    test('FormResult computes total reps correctly', () {
      final result = FormResult(
        correctReps: 8,
        wrongReps: 2,
        mistakes: [Mistake(categoryKey: 'knee_valgus', count: 2)],
      );

      expect(result.totalReps, 10);
      expect(result.correctReps, 8);
      expect(result.wrongReps, 2);
    });

    test('FormResult serializes to JSON correctly', () {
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

  group('FormMath - Angle Calculations', () {
    test('findAngle calculates 90 degree angle correctly', () {
      final pointA = Offset(0, 0);
      final pointB = Offset(100, 100);
      final vertex = Offset(0, 100);

      final angle = FormMath.findAngle(pointA, pointB, vertex);
      expect(angle, closeTo(90.0, 0.5));
    });

    test('findAngle calculates 180 degree angle correctly', () {
      final pointA = Offset(0, 0);
      final pointB = Offset(100, 0);
      final vertex = Offset(50, 0);

      final angle = FormMath.findAngle(pointA, pointB, vertex);
      expect(angle, closeTo(180.0, 0.5));
    });

    test('horizontalDistance calculates correctly', () {
      final a = Offset(0, 50);
      final b = Offset(100, 50);

      final distance = FormMath.horizontalDistance(a, b);
      expect(distance, 100.0);
    });

    test('verticalDistance calculates correctly', () {
      final a = Offset(50, 0);
      final b = Offset(50, 100);

      final distance = FormMath.verticalDistance(a, b);
      expect(distance, 100.0);
    });

    test('Euclidean distance calculates correctly', () {
      final a = Offset(0, 0);
      final b = Offset(3, 4);

      final distance = FormMath.distance(a, b);
      expect(distance, closeTo(5.0, 0.1)); // 3-4-5 triangle
    });
  });

  group('PoseLandmark and Pose Models', () {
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
      expect(pose[25]?.x, 0.25); // LEFT_KNEE
      expect(pose[32]?.x, 0.32);
      expect(pose[33], isNull);
    });

    test('ML Kit landmark maps are converted without a runtime error', () {
      final pose = Pose.fromMlkit(
        _FakeMlKitPose({
          1: const _FakeMlKitLandmark(30, 40, 2, .90),
          0: const _FakeMlKitLandmark(10, 20, 1, .95),
        }),
        sourceWidth: 100,
        sourceHeight: 200,
      );

      expect(pose.landmarks, hasLength(2));
      expect(pose[0]?.type, 0);
      expect(pose[1]?.type, 1);
      expect(pose[0]?.x, closeTo(.1, .0001));
      expect(pose[1]?.y, closeTo(.2, .0001));
    });

    test('Pose landmark constants are correct', () {
      expect(Pose.NOSE, 0);
      expect(Pose.LEFT_SHOULDER, 11);
      expect(Pose.RIGHT_SHOULDER, 12);
      expect(Pose.LEFT_ELBOW, 13);
      expect(Pose.LEFT_KNEE, 25);
      expect(Pose.RIGHT_KNEE, 26);
      expect(Pose.LEFT_ANKLE, 27);
      expect(Pose.RIGHT_ANKLE, 28);
    });
  });

  group('Mistake Tracking', () {
    test('Mistake creation and counting', () {
      final mistake = Mistake(categoryKey: 'knee_valgus');

      expect(mistake.categoryKey, 'knee_valgus');
      expect(mistake.count, 1);

      mistake.count += 1;
      expect(mistake.count, 2);
    });

    test('Multiple mistakes tracked correctly', () {
      final mistakes = [
        Mistake(categoryKey: 'knee_valgus', count: 3),
        Mistake(categoryKey: 'back_lean', count: 2),
        Mistake(categoryKey: 'insufficient_depth', count: 1),
      ];

      expect(mistakes.length, 3);
      expect(mistakes[0].count, 3);
      expect(mistakes[1].count, 2);
      expect(mistakes[2].count, 1);
    });
  });

  group('Exercise Thresholds Configuration', () {
    test('ExerciseThresholds stores and retrieves values', () {
      final thresholds = ExerciseThresholds(
        data: {
          'start_angle': 150.0,
          'depth_angle': 75.0,
          'error_back_lean': 50.0,
        },
      );

      expect(thresholds['start_angle'], 150.0);
      expect(thresholds['depth_angle'], 75.0);
      expect(thresholds['error_back_lean'], 50.0);
    });

    test('ExerciseThresholds getDouble method works', () {
      final thresholds = ExerciseThresholds(
        data: {'value1': 10.5, 'value2': 20},
      );

      expect(thresholds.getDouble('value1'), 10.5);
      expect(thresholds.getDouble('value2'), 20.0);
      expect(thresholds.getDouble('missing', defaultValue: 0.0), 0.0);
    });

    test('ExerciseThresholds getInt method works', () {
      final thresholds = ExerciseThresholds(
        data: {'value1': 10, 'value2': 20.5},
      );

      expect(thresholds.getInt('value1'), 10);
      expect(thresholds.getInt('value2'), 20);
      expect(thresholds.getInt('missing', defaultValue: 0), 0);
    });
  });

  group('Processor Type Mapping', () {
    test('All exercises map to correct processor types', () {
      expect(FormEngineFactory.getProcessorType('bodyweight_squat'), 'squat');
      expect(FormEngineFactory.getProcessorType('leg_press_machine'), 'squat');
      expect(FormEngineFactory.getProcessorType('bicep_curl'), 'curl');
      expect(FormEngineFactory.getProcessorType('hammer_curl'), 'curl');
      expect(FormEngineFactory.getProcessorType('deadlift'), 'hinge');
      expect(FormEngineFactory.getProcessorType('kettlebell_swing'), 'hinge');
      expect(FormEngineFactory.getProcessorType('lunge'), 'lunge');
      expect(FormEngineFactory.getProcessorType('pushup'), 'press');
      expect(
        FormEngineFactory.getProcessorType('chest_press_machine'),
        'press',
      );
      expect(FormEngineFactory.getProcessorType('lat_pulldown'), 'pull');
      expect(FormEngineFactory.getProcessorType('seated_row'), 'pull');
      expect(FormEngineFactory.getProcessorType('plank'), 'hold');
      expect(FormEngineFactory.getProcessorType('wall_sit'), 'hold');
    });
  });

  group('Curl rep classification', () {
    test('a complete curl with stable form counts as correct', () {
      final processor = CurlProcessor(
        thresholds: ExerciseThresholds(
          data: const {
            'down_angle': 120.0,
            'up_angle': 90.0,
            'error_elbow_drift': 40.0,
          },
        ),
      );

      for (final angle in <double>[
        180,
        180,
        105,
        80,
        70,
        70,
        70,
        105,
        180,
        180,
        180,
      ]) {
        processor.addFrame(_curlPose(angle), 640, 480);
      }

      expect(processor.reps, 1);
      expect(processor.improperReps, 0);
    });

    test('one noisy elbow-drift frame does not invalidate a correct rep', () {
      final processor = CurlProcessor(
        thresholds: ExerciseThresholds(
          data: const {
            'down_angle': 120.0,
            'up_angle': 90.0,
            'error_elbow_drift': 40.0,
          },
        ),
      );

      for (final frame in <(double, double)>[
        (180, 0),
        (180, 0),
        (105, 0),
        (80, 55),
        (70, 0),
        (70, 0),
        (70, 0),
        (105, 0),
        (180, 0),
        (180, 0),
        (180, 0),
      ]) {
        processor.addFrame(
          _curlPose(frame.$1, driftDegrees: frame.$2),
          640,
          480,
        );
      }

      expect(processor.reps, 1);
      expect(processor.improperReps, 0);
      expect(processor.compileMistakes(), isEmpty);
    });
  });

  group('Squat rep classification', () {
    test('bodyweight squat responds when both legs are visible', () {
      final processor = SquatProcessor(
        thresholds: ExerciseThresholds(
          data: const {
            'start_angle': 150.0,
            'depth_angle': 75.0,
            'error_back_lean': 50.0,
            'error_knee_valgus': .85,
          },
        ),
      );

      for (final angle in <double>[
        170,
        170,
        110,
        70,
        60,
        60,
        60,
        110,
        170,
        170,
        170,
      ]) {
        processor.addFrame(_squatPose(angle), 640, 480);
      }

      expect(processor.reps, 1);
      expect(processor.improperReps, 0);
    });
  });

  group('Invalid Exercise Handling', () {
    test('Unsupported exercise returns null from factory', () {
      final config = ExerciseThresholds(data: {});
      expect(
        FormEngineFactory.createEngine('unknown_exercise', config),
        isNull,
      );
    });

    test('isTracked returns false for unsupported exercise', () {
      expect(FormEngineFactory.isTracked('unknown_exercise'), false);
    });

    test('getSupportedMistakes returns empty list for unsupported', () {
      final mistakes = FormEngineFactory.getSupportedMistakes('unknown');
      expect(mistakes, isEmpty);
    });
  });
}

class _FakeMlKitPose {
  final Map<int, _FakeMlKitLandmark> landmarks;
  const _FakeMlKitPose(this.landmarks);
}

class _FakeMlKitLandmark {
  final double x;
  final double y;
  final double z;
  final double likelihood;

  const _FakeMlKitLandmark(this.x, this.y, this.z, this.likelihood);
}

Pose _curlPose(double elbowAngle, {double driftDegrees = 0}) {
  final landmarks = List.generate(
    33,
    (index) => PoseLandmark(x: .5, y: .5, z: 0, visibility: .1, type: index),
  );
  const shoulderX = .5;
  const shoulderY = .3;
  const upperArmPixels = 100.0;
  final driftRadians = driftDegrees * math.pi / 180;
  final elbowX = shoulderX + (upperArmPixels * math.sin(driftRadians) / 640);
  final elbowY = shoulderY + (upperArmPixels * math.cos(driftRadians) / 480);
  final shoulderDirection = math.atan2(shoulderY - elbowY, shoulderX - elbowX);
  final wristDirection = shoulderDirection + (elbowAngle * math.pi / 180);
  const armLength = .2;

  landmarks[Pose.RIGHT_SHOULDER] = PoseLandmark(
    x: shoulderX,
    y: shoulderY,
    z: 0,
    visibility: .99,
    type: Pose.RIGHT_SHOULDER,
  );
  landmarks[Pose.RIGHT_ELBOW] = PoseLandmark(
    x: elbowX,
    y: elbowY,
    z: 0,
    visibility: .99,
    type: Pose.RIGHT_ELBOW,
  );
  landmarks[Pose.RIGHT_WRIST] = PoseLandmark(
    x: elbowX + armLength * math.cos(wristDirection),
    y: elbowY + armLength * math.sin(wristDirection),
    z: 0,
    visibility: .99,
    type: Pose.RIGHT_WRIST,
  );
  return Pose(landmarks: landmarks);
}

Pose _squatPose(double kneeAngle) {
  final landmarks = List.generate(
    33,
    (index) => PoseLandmark(x: .5, y: .5, z: 0, visibility: .1, type: index),
  );

  void setSide({required bool left, required double xPixels}) {
    final hipIndex = left ? Pose.LEFT_HIP : Pose.RIGHT_HIP;
    final kneeIndex = left ? Pose.LEFT_KNEE : Pose.RIGHT_KNEE;
    final ankleIndex = left ? Pose.LEFT_ANKLE : Pose.RIGHT_ANKLE;
    final shoulderIndex = left ? Pose.LEFT_SHOULDER : Pose.RIGHT_SHOULDER;
    const hipY = 165.0;
    const kneeY = 270.0;
    const lowerLeg = 110.0;
    final hipDirection = math.atan2(hipY - kneeY, 0);
    final ankleDirection = hipDirection + (kneeAngle * math.pi / 180);

    PoseLandmark point(int type, double x, double y) =>
        PoseLandmark(x: x / 640, y: y / 480, z: 0, visibility: .99, type: type);

    landmarks[shoulderIndex] = point(shoulderIndex, xPixels, 75);
    landmarks[hipIndex] = point(hipIndex, xPixels, hipY);
    landmarks[kneeIndex] = point(kneeIndex, xPixels, kneeY);
    landmarks[ankleIndex] = point(
      ankleIndex,
      xPixels + lowerLeg * math.cos(ankleDirection),
      kneeY + lowerLeg * math.sin(ankleDirection),
    );
  }

  setSide(left: true, xPixels: 255);
  setSide(left: false, xPixels: 385);
  return Pose(landmarks: landmarks);
}
