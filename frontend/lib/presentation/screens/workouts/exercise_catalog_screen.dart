import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/presentation/screens/workouts/exercise_how_to_screen.dart';
import 'package:flutter/material.dart';
import 'package:fit_guard_app/shared/loading_states.dart';

class ExerciseCatalogScreen extends StatefulWidget {
  const ExerciseCatalogScreen({super.key});
  @override
  State<ExerciseCatalogScreen> createState() => _ExerciseCatalogScreenState();
}

class _ExerciseCatalogScreenState extends State<ExerciseCatalogScreen> {
  String? _type;
  List<ExerciseCatalogItem> _cached = const [];
  bool _hasCache = false;
  late Future<List<ExerciseCatalogItem>> _future = _load();
  Future<List<ExerciseCatalogItem>> _load() async {
    final items = await FitGuardRepository.instance.getExercises(type: _type);
    _cached = items;
    _hasCache = true;
    return items;
  }

  Future<void> _retry() async {
    final next = _load();
    setState(() => _future = next);
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(title: const Text('Exercise Catalog')),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: SegmentedButton<String?>(
            segments: const [
              ButtonSegment(value: null, label: Text('All')),
              ButtonSegment(value: 'tracked', label: Text('Tracked')),
              ButtonSegment(value: 'guided', label: Text('Guided')),
            ],
            selected: {_type},
            onSelectionChanged: (value) {
              setState(() {
                _type = value.first;
                _future = _load();
              });
            },
          ),
        ),
        Expanded(
          child: FutureBuilder<List<ExerciseCatalogItem>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !_hasCache) {
                return OfflineAwareLoading(
                  onRetry: _retry,
                  skeleton: const ListSkeleton(),
                );
              }
              if (snapshot.hasError && !_hasCache) {
                return DataErrorState(error: snapshot.error, onRetry: _retry);
              }
              final items = snapshot.data ?? _cached;
              return ListView.builder(
                itemCount: items.length,
                itemBuilder: (context, index) {
                  final item = items[index];
                  return ListTile(
                    leading: Icon(
                      item.isTracked ? Icons.videocam : Icons.play_circle,
                      color: AppColors.primary,
                    ),
                    title: Text(item.name),
                    subtitle: Text(
                      item.category.isEmpty
                          ? item.type
                          : '${item.type} · ${item.category}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ExerciseHowToScreen(exercise: item),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    ),
  );
}
