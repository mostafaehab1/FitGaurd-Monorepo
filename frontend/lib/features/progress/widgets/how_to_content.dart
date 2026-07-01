// Curated "How to" content per exercise: a local demo GIF, numbered steps,
// worked muscles (mapped to muscle-map slugs) and form tips.
// Demo GIFs: fitnessprogramer.com (bundled locally in assets/exercise_gifs/).

class HowToContent {
  final String title;
  final String gifAsset; // '' when no demo animation is available
  final String source;
  final List<String> steps;
  final List<String> primaryMuscles; // muscle-map slugs
  final List<String> secondaryMuscles; // muscle-map slugs
  final List<String> tips;
  const HowToContent({
    required this.title,
    required this.gifAsset,
    required this.source,
    required this.steps,
    required this.primaryMuscles,
    required this.secondaryMuscles,
    required this.tips,
  });

  bool get hasGif => gifAsset.isNotEmpty;

  // slug -> hex for the muscle map (primary overrides secondary).
  Map<String, String> get muscleHighlight {
    final map = <String, String>{};
    for (final s in secondaryMuscles) {
      map[s] = '#F59E0B';
    }
    for (final s in primaryMuscles) {
      map[s] = '#EF4444';
    }
    return map;
  }
}

const String _gifDir = 'assets/exercise_gifs';

const Map<String, HowToContent> _byKey = {
  'bodyweight_squat': HowToContent(
    title: 'Bodyweight Squat',
    gifAsset: '$_gifDir/bodyweight_squat.gif',
    source: 'FitnessProgramer',
    steps: [
      'Stand with your feet shoulder-width apart, toes turned slightly out.',
      'Brace your core and keep your chest tall, arms out for balance.',
      'Push your hips back and bend your knees, lowering until your thighs are about parallel to the floor.',
      'Keep your knees tracking over your toes and your heels flat.',
      'Drive through your heels to stand back up and squeeze your glutes at the top.',
    ],
    primaryMuscles: ['quadriceps', 'gluteal'],
    secondaryMuscles: ['hamstring', 'adductors', 'calves', 'abs'],
    tips: [
      "Don't let your knees cave inward.",
      "Keep your heels planted — don't rise onto your toes.",
    ],
  ),
  'deadlift': HowToContent(
    title: 'Deadlift',
    gifAsset: '$_gifDir/deadlift.gif',
    source: 'FitnessProgramer',
    steps: [
      'Stand with your feet hip-width apart, the bar over your mid-foot.',
      'Hinge at the hips and grip the bar just outside your knees.',
      'Flatten your back, lift your chest, and take the slack out of the bar.',
      'Drive through the floor, keeping the bar close to your legs.',
      'Stand tall by extending your hips and knees together, then lower under control.',
    ],
    primaryMuscles: ['gluteal', 'hamstring', 'lower-back'],
    secondaryMuscles: ['quadriceps', 'trapezius', 'forearm', 'abs'],
    tips: [
      "Don't round your lower back.",
      'Keep the bar close to your body throughout.',
    ],
  ),
  'bicep_curl': HowToContent(
    title: 'Bicep Curl',
    gifAsset: '$_gifDir/bicep_curl.gif',
    source: 'FitnessProgramer',
    steps: [
      'Stand tall holding a dumbbell in each hand, palms facing forward.',
      'Keep your elbows pinned to your sides.',
      'Curl the weights up by contracting your biceps.',
      'Squeeze at the top, then lower slowly under control.',
      'Keep your torso still — no swinging.',
    ],
    primaryMuscles: ['biceps'],
    secondaryMuscles: ['forearm'],
    tips: [
      "Don't swing your torso to lift the weight.",
      "Control the lowering phase — don't just drop it.",
    ],
  ),
  'hammer_curl': HowToContent(
    title: 'Hammer Curl',
    gifAsset: '$_gifDir/hammer_curl.gif',
    source: 'FitnessProgramer',
    steps: [
      'Stand tall with a dumbbell in each hand, palms facing your thighs.',
      'Keep your elbows tucked to your sides.',
      'Curl the weights up while keeping your palms facing each other.',
      'Squeeze at the top, then lower slowly.',
      'Keep your wrists straight and your torso still.',
    ],
    primaryMuscles: ['biceps', 'forearm'],
    secondaryMuscles: ['forearm'],
    tips: [
      'Keep your elbows still at your sides.',
      "Don't use momentum to lift.",
    ],
  ),
  'kettlebell_swing': HowToContent(
    title: 'Kettlebell Swing',
    gifAsset: '$_gifDir/kettlebell_swing.gif',
    source: 'FitnessProgramer',
    steps: [
      'Stand slightly wider than shoulder-width, kettlebell on the floor in front of you.',
      'Hinge at the hips and grip the handle with both hands.',
      'Hike the bell back between your legs.',
      'Snap your hips forward explosively to swing the bell to chest height.',
      'Let it fall back into the next hinge and repeat.',
    ],
    primaryMuscles: ['gluteal', 'hamstring'],
    secondaryMuscles: ['lower-back', 'abs', 'deltoids'],
    tips: [
      'Power comes from your hips, not your arms.',
      "Don't squat the swing — hinge at the hips.",
    ],
  ),
  'leg_press_machine': HowToContent(
    title: 'Leg Press',
    gifAsset: '$_gifDir/leg_press_machine.gif',
    source: 'FitnessProgramer',
    steps: [
      'Sit back with your back and head against the pad.',
      'Place your feet shoulder-width on the platform.',
      'Release the safeties and lower the platform until your knees reach about 90°.',
      'Keep your lower back flat against the seat.',
      'Press through your heels to extend, without locking the knees hard.',
    ],
    primaryMuscles: ['quadriceps', 'gluteal'],
    secondaryMuscles: ['hamstring', 'calves'],
    tips: [
      "Don't let your lower back round off the seat.",
      "Don't lock your knees at the top.",
    ],
  ),
  'lunge': HowToContent(
    title: 'Lunge',
    gifAsset: '$_gifDir/lunge.gif',
    source: 'FitnessProgramer',
    steps: [
      'Stand tall with your feet hip-width apart.',
      'Take a controlled step forward with one leg.',
      'Lower until both knees are bent about 90°, front shin vertical.',
      'Keep your torso upright and front knee over your ankle.',
      'Push through your front heel to return, then alternate legs.',
    ],
    primaryMuscles: ['quadriceps', 'gluteal'],
    secondaryMuscles: ['hamstring', 'adductors', 'calves'],
    tips: [
      "Don't let your front knee drift past your toes.",
      'Keep your torso upright, not leaning forward.',
    ],
  ),
  'pushup': HowToContent(
    title: 'Push-Up',
    gifAsset: '$_gifDir/pushup.gif',
    source: 'FitnessProgramer',
    steps: [
      'Start in a plank with your hands slightly wider than your shoulders.',
      'Brace your core and squeeze your glutes so your body is a straight line.',
      'Lower your chest toward the floor, elbows about 45° from your body.',
      'Stop when your chest is just above the floor.',
      'Press back up to full arm extension.',
    ],
    primaryMuscles: ['chest', 'triceps'],
    secondaryMuscles: ['deltoids', 'abs'],
    tips: [
      "Don't let your hips sag or pike up.",
      "Don't flare your elbows straight out to the sides.",
    ],
  ),
  'chest_press_machine': HowToContent(
    title: 'Chest Press (Machine)',
    gifAsset: '$_gifDir/chest_press_machine.gif',
    source: 'FitnessProgramer',
    steps: [
      'Adjust the seat so the handles sit at mid-chest level.',
      'Sit back with your shoulders down and back against the pad.',
      'Grip the handles and keep your feet flat on the floor.',
      'Press forward until your arms are extended but not locked.',
      'Return slowly under control until your chest feels a stretch.',
    ],
    primaryMuscles: ['chest'],
    secondaryMuscles: ['triceps', 'deltoids'],
    tips: [
      "Don't shrug your shoulders up toward your ears.",
      "Don't lock your elbows aggressively at the end.",
    ],
  ),
  'lat_pulldown': HowToContent(
    title: 'Lat Pulldown',
    gifAsset: '$_gifDir/lat_pulldown.gif',
    source: 'FitnessProgramer',
    steps: [
      'Set the thigh pad and grab the bar slightly wider than shoulder-width.',
      'Sit tall with your chest lifted and a slight lean back.',
      'Pull the bar down to your upper chest, driving your elbows down.',
      'Squeeze your shoulder blades together at the bottom.',
      'Return the bar slowly until your arms are fully extended.',
    ],
    primaryMuscles: ['upper-back'],
    secondaryMuscles: ['biceps', 'forearm', 'trapezius'],
    tips: [
      "Don't pull the bar behind your neck.",
      "Don't lean back excessively or use momentum.",
    ],
  ),
  'seated_row': HowToContent(
    title: 'Seated Row',
    gifAsset: '$_gifDir/seated_row.gif',
    source: 'FitnessProgramer',
    steps: [
      'Sit with your chest up, knees slightly bent, and grab the handle.',
      'Keep your back straight and your shoulders down.',
      'Pull the handle to your stomach, driving your elbows back.',
      'Squeeze your shoulder blades together and pause.',
      'Extend your arms slowly without rounding your back.',
    ],
    primaryMuscles: ['upper-back', 'trapezius'],
    secondaryMuscles: ['biceps', 'forearm'],
    tips: [
      "Don't round your back or hunch forward.",
      "Don't yank with your arms — lead with your back.",
    ],
  ),
  'plank': HowToContent(
    title: 'Plank',
    gifAsset: '$_gifDir/plank.gif',
    source: 'FitnessProgramer',
    steps: [
      'Set your forearms on the floor, elbows under your shoulders.',
      'Extend your legs back with your toes on the floor.',
      'Brace your core and squeeze your glutes.',
      'Keep a straight line from head to heels — no sagging or piking.',
      'Hold, breathing steadily, for the target time.',
    ],
    primaryMuscles: ['abs'],
    secondaryMuscles: ['obliques', 'deltoids', 'gluteal', 'lower-back'],
    tips: [
      "Don't let your hips sag toward the floor.",
      "Don't hold your breath — breathe steadily.",
    ],
  ),
  'wall_sit': HowToContent(
    title: 'Wall Sit',
    gifAsset: '',
    source: '',
    steps: [
      'Stand with your back flat against a wall, feet shoulder-width apart.',
      'Walk your feet out and slide down until your thighs are parallel to the floor.',
      'Keep your knees above your ankles, not past your toes.',
      'Press your back into the wall and keep your weight in your heels.',
      'Hold for the target time, breathing steadily.',
    ],
    primaryMuscles: ['quadriceps'],
    secondaryMuscles: ['gluteal', 'calves'],
    tips: [
      "Don't let your knees travel past your toes.",
      'Keep your back flat against the wall.',
    ],
  ),
};

// Keyword fallback for guided exercises that have no trackedKey.
const Map<String, String> _nameKeywords = {
  'squat': 'bodyweight_squat',
  'deadlift': 'deadlift',
  'hammer': 'hammer_curl',
  'curl': 'bicep_curl',
  'kettlebell': 'kettlebell_swing',
  'swing': 'kettlebell_swing',
  'leg press': 'leg_press_machine',
  'lunge': 'lunge',
  'push': 'pushup',
  'chest press': 'chest_press_machine',
  'lat pull': 'lat_pulldown',
  'pulldown': 'lat_pulldown',
  'row': 'seated_row',
  'plank': 'plank',
  'wall sit': 'wall_sit',
};

/// Resolves How-to content by trackedKey first, then by name keywords.
HowToContent? howToFor({required String trackedKey, required String name}) {
  final byKey = _byKey[trackedKey.trim()];
  if (byKey != null) return byKey;
  final lower = name.toLowerCase();
  for (final entry in _nameKeywords.entries) {
    if (lower.contains(entry.key)) return _byKey[entry.value];
  }
  return null;
}
