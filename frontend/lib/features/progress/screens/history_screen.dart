import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/progress/models/session_history.dart';
import 'package:flutter/material.dart';
import 'package:fit_guard_app/shared/loading_states.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<SessionHistoryEntry> _cached = const [];
  bool _hasCache = false;
  late Future<List<SessionHistoryEntry>> _future = _load();
  bool? _tracked;

  Future<List<SessionHistoryEntry>> _load() async {
    final sessions = await FitGuardRepository.instance.getSessions();
    final entries = sessions.expand(SessionHistoryEntry.fromSession).toList()
      ..sort((a, b) => b.endedAt.compareTo(a.endedAt));
    _cached = entries;
    _hasCache = true;
    return entries;
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      title: const Text('Workout History'),
    ),
    body: FutureBuilder<List<SessionHistoryEntry>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !_hasCache) {
          return OfflineAwareLoading(
            onRetry: _refresh,
            skeleton: const ListSkeleton(showHeader: true),
          );
        }
        if (snapshot.hasError && !_hasCache) {
          return DataErrorState(error: snapshot.error, onRetry: _refresh);
        }
        final all = snapshot.data ?? _cached;
        final entries = all.where((entry) {
          if (_tracked == null) return true;
          return (entry.source == 'device_cv') == _tracked;
        }).toList();
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              SegmentedButton<bool?>(
                segments: const [
                  ButtonSegment(value: null, label: Text('All')),
                  ButtonSegment(value: true, label: Text('Tracked')),
                  ButtonSegment(value: false, label: Text('Guided')),
                ],
                selected: {_tracked},
                onSelectionChanged: (value) =>
                    setState(() => _tracked = value.first),
              ),
              const SizedBox(height: 16),
              if (entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(30),
                  child: Text(
                    'Completed sessions will appear here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                ...entries.map(
                  (entry) => _HistoryCard(
                    entry: entry,
                    onTap: entry.sessionId.isEmpty
                        ? null
                        : () => _showSession(entry.sessionId),
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );

  Future<void> _showSession(String id) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _SessionDetails(sessionId: id),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  final SessionHistoryEntry entry;
  final VoidCallback? onTap;
  const _HistoryCard({required this.entry, this.onTap});
  @override
  Widget build(BuildContext context) => Card(
    color: AppColors.cardBackground,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  entry.source == 'device_cv'
                      ? Icons.videocam
                      : Icons.check_circle,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    entry.name,
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Text(
                  '${entry.endedAt.year}-${entry.endedAt.month}-${entry.endedAt.day}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Reps ${entry.totalReps}'),
                Text('Correct ${entry.correctReps}'),
                Text('Wrong ${entry.wrongReps}'),
                Text('${(entry.accuracy * 100).round()}%'),
              ],
            ),
            if (entry.mistakes.isNotEmpty)
              Wrap(
                spacing: 6,
                children: entry.mistakes
                    .map((item) => Chip(label: Text(item)))
                    .toList(),
              ),
          ],
        ),
      ),
    ),
  );
}

class _SessionDetails extends StatefulWidget {
  final String sessionId;

  const _SessionDetails({required this.sessionId});

  @override
  State<_SessionDetails> createState() => _SessionDetailsState();
}

class _SessionDetailsState extends State<_SessionDetails> {
  late Future<Map<String, dynamic>> _future = _load();

  Future<Map<String, dynamic>> _load() =>
      FitGuardRepository.instance.getSession(widget.sessionId);

  Future<void> _retry() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Map<String, dynamic>>(
    future: _future,
    builder: (context, snapshot) {
      if (snapshot.connectionState == ConnectionState.waiting) {
        return const SizedBox(height: 320, child: ListSkeleton(itemCount: 3));
      }
      if (snapshot.hasError) {
        return SizedBox(
          height: 260,
          child: DataErrorState(error: snapshot.error, onRetry: _retry),
        );
      }
      final session = snapshot.data ?? const <String, dynamic>{};
      final summary = session['summary'] is Map
          ? Map<String, dynamic>.from(session['summary'] as Map)
          : const <String, dynamic>{};
      final efforts = session['efforts'] is List
          ? session['efforts'] as List
          : const [];
      return DraggableScrollableSheet(
        expand: false,
        initialChildSize: .72,
        builder: (context, controller) => ListView(
          controller: controller,
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              (session['dayFocus'] ?? 'Workout session').toString(),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Text('Source: ${session['source'] ?? '-'}'),
            Text('Total reps: ${summary['totalReps'] ?? 0}'),
            Text('Correct reps: ${summary['correctReps'] ?? 0}'),
            Text('Wrong reps: ${summary['wrongReps'] ?? 0}'),
            Text('Accuracy: ${summary['accuracy'] ?? '-'}'),
            const SizedBox(height: 16),
            const Text(
              'Exercise efforts',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            ...efforts.whereType<Map>().map(
              (effort) => ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  (effort['exerciseName'] ?? effort['trackedKey'] ?? 'Exercise')
                      .toString(),
                ),
                subtitle: Text(
                  '${effort['correctReps'] ?? 0} correct · ${effort['wrongReps'] ?? 0} wrong',
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}
