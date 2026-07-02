import 'package:fit_guard_app/Core/form_checking.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('prioritizes corrections over positive feedback', () {
    final engine = FormCoachCueEngine();

    final cue = engine.nextCue(
      liveFeedback: ['GOOD DEPTH', 'DONT LEAN FORWARD'],
      correctReps: 0,
      wrongReps: 0,
      now: DateTime(2026),
    );

    expect(cue?.phrase, 'Raise your chest');
    expect(cue?.tone, CoachCueTone.correction);
  });

  test('does not say good rep when a wrong rep is added', () {
    final engine = FormCoachCueEngine();

    final cue = engine.nextCue(
      liveFeedback: ['GOOD REP'],
      correctReps: 0,
      wrongReps: 1,
      now: DateTime(2026),
    );

    expect(cue?.phrase, 'Reset your form');
    expect(cue?.tone, CoachCueTone.correction);
  });

  test('speaks back lean correction with the detected angle', () {
    final cue = FormCoachCueEngine.cueForFeedback('BACK LEAN 54 DEGREES');

    expect(cue?.phrase, 'Your back is leaning 54 degrees. Raise your chest');
    expect(cue?.tone, CoachCueTone.correction);
  });
}
