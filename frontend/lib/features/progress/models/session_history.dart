class SessionHistoryEntry {
  final String id;
  final String sessionId;
  final String name;
  final String trackedKey;
  final String source;
  final DateTime endedAt;
  final int totalReps;
  final int correctReps;
  final int wrongReps;
  final double accuracy;
  final List<String> mistakes;

  const SessionHistoryEntry({
    required this.id,
    required this.sessionId,
    required this.name,
    required this.trackedKey,
    required this.source,
    required this.endedAt,
    required this.totalReps,
    required this.correctReps,
    required this.wrongReps,
    required this.accuracy,
    required this.mistakes,
  });

  static List<SessionHistoryEntry> fromSession(Map<String, dynamic> session) {
    final efforts = session['efforts'] is List
        ? session['efforts'] as List
        : const [];
    final summary = session['summary'] is Map
        ? Map<String, dynamic>.from(session['summary'] as Map)
        : const <String, dynamic>{};
    final endedAt =
        DateTime.tryParse(
          (session['endedAt'] ?? session['createdAt'] ?? '').toString(),
        ) ??
        DateTime.now();
    return efforts.whereType<Map>().map((raw) {
      final effort = Map<String, dynamic>.from(raw);
      final mistakes = effort['mistakes'] is List
          ? (effort['mistakes'] as List).whereType<Map>().map((item) {
              final data = Map<String, dynamic>.from(item);
              return '${data['categoryKey'] ?? 'mistake'} (${data['count'] ?? 0})';
            }).toList()
          : const <String>[];
      return SessionHistoryEntry(
        id: '${session['id'] ?? session['_id'] ?? ''}-${effort['trackedKey'] ?? ''}',
        sessionId: (session['id'] ?? session['_id'] ?? '').toString(),
        name: (effort['exerciseName'] ?? session['dayFocus'] ?? 'Exercise')
            .toString(),
        trackedKey: (effort['trackedKey'] ?? '').toString(),
        source: (session['source'] ?? 'manual').toString(),
        endedAt: endedAt,
        totalReps: _int(effort['totalReps']),
        correctReps: _int(effort['correctReps']),
        wrongReps: _int(effort['wrongReps']),
        accuracy: _double(effort['accuracy'] ?? summary['accuracy']),
        mistakes: mistakes,
      );
    }).toList();
  }
}

int _int(dynamic value) =>
    value is num ? value.round() : int.tryParse(value?.toString() ?? '') ?? 0;
double _double(dynamic value) => value is num
    ? value.toDouble()
    : double.tryParse(value?.toString() ?? '') ?? 0;
