import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum CoachCueTone { correction, positive }

class CoachCue {
  final String phrase;
  final CoachCueTone tone;

  const CoachCue(this.phrase, this.tone);

  bool get isCorrection => tone == CoachCueTone.correction;
}

class FormCoachCueEngine {
  static const _globalCooldown = Duration(milliseconds: 1600);
  static const _correctionCooldown = Duration(seconds: 4);
  static const _positiveCooldown = Duration(seconds: 3);

  final Map<String, DateTime> _lastCueTimes = {};
  DateTime? _lastCueAt;
  int _lastCorrectReps = 0;
  int _lastWrongReps = 0;

  CoachCue? nextCue({
    required List<String> liveFeedback,
    required int correctReps,
    required int wrongReps,
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();
    final correctRepAdded = correctReps > _lastCorrectReps;
    final wrongRepAdded = wrongReps > _lastWrongReps;
    _lastCorrectReps = correctReps;
    _lastWrongReps = wrongReps;

    final correction = _firstCorrection(liveFeedback);
    if (correction != null) {
      if (_canUse(correction, timestamp)) {
        return _remember(correction, timestamp);
      }
      return null;
    }

    if (wrongRepAdded) {
      const cue = CoachCue('Reset your form', CoachCueTone.correction);
      if (_canUse(cue, timestamp)) return _remember(cue, timestamp);
      return null;
    }

    if (correctRepAdded) {
      const cue = CoachCue('Good rep', CoachCueTone.positive);
      if (_canUse(cue, timestamp)) return _remember(cue, timestamp);
    }

    final positive = _firstPositive(liveFeedback);
    if (positive != null && _canUse(positive, timestamp)) {
      return _remember(positive, timestamp);
    }

    return null;
  }

  void reset() {
    _lastCueTimes.clear();
    _lastCueAt = null;
    _lastCorrectReps = 0;
    _lastWrongReps = 0;
  }

  CoachCue? _firstCorrection(List<String> feedback) {
    for (final item in feedback) {
      final cue = cueForFeedback(item);
      if (cue != null && cue.isCorrection) return cue;
    }
    return null;
  }

  CoachCue? _firstPositive(List<String> feedback) {
    for (final item in feedback) {
      final cue = cueForFeedback(item);
      if (cue != null && !cue.isCorrection) return cue;
    }
    return null;
  }

  bool _canUse(CoachCue cue, DateTime now) {
    final lastAny = _lastCueAt;
    if (lastAny != null && now.difference(lastAny) < _globalCooldown) {
      return false;
    }

    final lastSame = _lastCueTimes[cue.phrase];
    final cooldown = cue.isCorrection ? _correctionCooldown : _positiveCooldown;
    if (lastSame != null && now.difference(lastSame) < cooldown) {
      return false;
    }

    return true;
  }

  CoachCue _remember(CoachCue cue, DateTime now) {
    _lastCueAt = now;
    _lastCueTimes[cue.phrase] = now;
    return cue;
  }

  static CoachCue? cueForFeedback(String feedback) {
    final normalized = _normalize(feedback);
    final leanCue = _leanCue(normalized);
    if (leanCue != null) return leanCue;

    switch (normalized) {
      case 'KNEES CAVING IN':
        return const CoachCue(
          'Keep your knees aligned',
          CoachCueTone.correction,
        );
      case 'DONT LEAN FORWARD':
      case 'KEEP CHEST UP':
        return const CoachCue('Raise your chest', CoachCueTone.correction);
      case 'GO LOWER':
        return const CoachCue('Go a little lower', CoachCueTone.correction);
      case 'KEEP ELBOWS PINNED':
        return const CoachCue(
          'Keep your elbows pinned',
          CoachCueTone.correction,
        );
      case 'FIX HIPS / BACK':
        return const CoachCue(
          'Keep your hips and back in line',
          CoachCueTone.correction,
        );
      case 'LOCK OUT ARMS':
        return const CoachCue('Lock out your arms', CoachCueTone.correction);
      case 'KEEP TORSO STABLE':
        return const CoachCue(
          'Keep your torso stable',
          CoachCueTone.correction,
        );
      case 'STAY UPRIGHT':
        return const CoachCue('Stay upright', CoachCueTone.correction);
      case 'KEEP BODY STRAIGHT':
        return const CoachCue(
          'Keep your body straight',
          CoachCueTone.correction,
        );
      case 'GOOD DEPTH':
        return const CoachCue('Good depth', CoachCueTone.positive);
      case 'GOOD REP':
        return const CoachCue('Good rep', CoachCueTone.positive);
      default:
        return null;
    }
  }

  static CoachCue? _leanCue(String normalized) {
    final match = RegExp(
      r'^(BACK|TORSO) LEAN (\d+) DEGREES$',
    ).firstMatch(normalized);
    if (match == null) return null;
    final bodyPart = match.group(1) == 'TORSO' ? 'torso' : 'back';
    final degrees = match.group(2);
    return CoachCue(
      'Your $bodyPart is leaning $degrees degrees. Raise your chest',
      CoachCueTone.correction,
    );
  }

  static String _normalize(String value) =>
      value.trim().toUpperCase().replaceAll(RegExp(r'\s+'), ' ');
}

class CoachCuePlayer {
  static const MethodChannel _channel = MethodChannel('fitguard/coach_cues');

  bool voiceEnabled = true;

  Future<void> play(CoachCue cue) async {
    await _vibrate(cue);
    if (!voiceEnabled) return;

    try {
      await _channel.invokeMethod<void>('speak', {'phrase': cue.phrase});
    } on MissingPluginException {
      if (kDebugMode) {
        debugPrint('Coach voice is not implemented on this platform.');
      }
    } on PlatformException catch (error) {
      if (kDebugMode) debugPrint('Coach voice failed: ${error.message}');
    }
  }

  Future<void> stop() async {
    try {
      await _channel.invokeMethod<void>('stop');
    } on MissingPluginException {
      // No native voice bridge on this platform.
    } on PlatformException catch (error) {
      if (kDebugMode) debugPrint('Coach voice stop failed: ${error.message}');
    }
  }

  Future<void> _vibrate(CoachCue cue) {
    if (cue.isCorrection) return HapticFeedback.mediumImpact();
    return HapticFeedback.lightImpact();
  }
}
