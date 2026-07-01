import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import 'package:fit_guard_app/features/progress/widgets/muscle_paths.dart';

/// Renders the anatomical body (front or back) from react-native-body-highlighter
/// path data (MIT). Each muscle group is filled by [highlight] (slug -> hex),
/// falling back to a neutral muscle tone. Used for both injury risk and
/// muscles-worked views.
class MuscleMap extends StatelessWidget {
  final bool front;
  final Map<String, String> highlight;
  const MuscleMap({super.key, required this.front, required this.highlight});

  // Non-muscle parts keep a neutral skin tone regardless of highlight.
  static const Set<String> _skin = {
    'head',
    'hair',
    'hands',
    'feet',
    'ankles',
    'knees',
    'tibialis',
  };

  static const String _neutralMuscle = '#C4CDDA';
  static const String _skinTone = '#D8DEE8';
  static const String _outline = '#94A3B8';

  @override
  Widget build(BuildContext context) {
    final muscles = front ? frontMuscles : backMuscles;
    final viewBox = front ? '0 0 724 1448' : '724 0 724 1448';

    final buffer = StringBuffer()
      ..write('<svg xmlns="http://www.w3.org/2000/svg" viewBox="$viewBox">')
      ..write(
        '<g stroke="$_outline" stroke-width="1.5" '
        'stroke-linejoin="round" stroke-linecap="round">',
      );
    muscles.forEach((slug, paths) {
      final fill = _skin.contains(slug)
          ? _skinTone
          : (highlight[slug] ?? _neutralMuscle);
      for (final d in paths) {
        buffer.write('<path d="$d" fill="$fill"/>');
      }
    });
    buffer.write('</g></svg>');

    return SvgPicture.string(buffer.toString(), fit: BoxFit.contain);
  }
}

/// Maps a backend injury-risk region to the muscle slugs it affects.
const Map<String, List<String>> kRegionToSlugs = {
  'shoulder': ['deltoids', 'chest', 'trapezius', 'upper-back'],
  'neck': ['neck', 'trapezius'],
  'elbow': ['biceps', 'triceps'],
  'wrist': ['forearm'],
  'lower back': ['lower-back', 'abs', 'obliques'],
  'back': ['upper-back', 'lower-back'],
  'hip': ['gluteal', 'adductors'],
  'knee': ['quadriceps', 'hamstring'],
  'ankle': ['calves', 'tibialis'],
};
