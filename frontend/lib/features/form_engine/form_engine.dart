class FormMistakeEvent {
  final String categoryKey;
  final int count;
  const FormMistakeEvent({required this.categoryKey, required this.count});
  Map<String, dynamic> toJson() => {'categoryKey': categoryKey, 'count': count};
}

class FormEngineSnapshot {
  final int correctReps;
  final int wrongReps;
  final String cue;
  final List<FormMistakeEvent> mistakes;
  const FormEngineSnapshot({
    required this.correctReps,
    required this.wrongReps,
    required this.cue,
    required this.mistakes,
  });
}

abstract class FormEngineSession {
  Stream<FormEngineSnapshot> get snapshots;
  Future<FormEngineSnapshot> finish();
  Future<void> dispose();
}

abstract class FormEngineFactory {
  Future<FormEngineSession> start({
    required String trackedKey,
    required Map<String, dynamic> cvConfig,
  });
}

class FormEngineRegistry {
  FormEngineRegistry._();
  static FormEngineFactory? factory;
}
