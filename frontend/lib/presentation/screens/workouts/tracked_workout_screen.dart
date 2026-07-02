import 'package:camera/camera.dart';
import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/form_checking.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/presentation/screens/workouts/on_device_form_tracking.dart';
import 'package:fit_guard_app/presentation/screens/workouts/video_tester_screen.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class TrackedWorkoutScreen extends StatefulWidget {
  final WorkoutDayPlan day;
  final List<ExerciseCatalogItem> exercises;
  const TrackedWorkoutScreen({
    super.key,
    required this.day,
    required this.exercises,
  });
  @override
  State<TrackedWorkoutScreen> createState() => _TrackedWorkoutScreenState();
}

class _TrackedWorkoutScreenState extends State<TrackedWorkoutScreen> {
  final List<Map<String, dynamic>> _efforts = [];
  final OnDeviceFormTrackingController _tracker =
      OnDeviceFormTrackingController();
  Map<String, dynamic>? _cvConfig;
  DateTime? _startedAt;
  int _index = 0;
  bool _busy = false;

  List<PlanExerciseItem> get _items => widget.day.items.where((item) {
    final exercise = widget.exercises.where(
      (value) => value.trackedKey == item.trackedKey,
    );
    return exercise.isNotEmpty && exercise.first.isTracked;
  }).toList();

  @override
  void dispose() {
    _tracker.dispose();
    super.dispose();
  }

  Future<void> _flipCamera() async {
    await _tracker.switchCamera();
    if (!mounted) return;
    final message = _tracker.flipMessage;
    if (message.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  Future<void> _start() async {
    if (_items.isEmpty) {
      _error('This day has no tracked exercises.');
      return;
    }
    final key = _items[_index].trackedKey.trim();
    if (key.isEmpty || !FormEngineFactory.isTracked(key)) {
      _error('This exercise has no valid trackedKey.');
      return;
    }
    setState(() => _busy = true);
    try {
      _cvConfig ??= await FitGuardRepository.instance.getCvConfig();
      _startedAt ??= DateTime.now();
      await _startCurrent();
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Tracked workout camera failed: $error\n$stackTrace');
      }
      _error(
        isOfflineError(error)
            ? 'No internet connection. Check your connection and try again.'
            : _cameraErrorMessage(error),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _startCurrent() async {
    final item = _items[_index];
    if (item.trackedKey.isEmpty ||
        !FormEngineFactory.isTracked(item.trackedKey) ||
        _cvConfig![item.trackedKey] is! Map) {
      throw ApiError(
        message: 'Missing trackedKey/CV config for ${item.exerciseName}.',
      );
    }
    await _tracker.start(
      trackedKey: item.trackedKey,
      thresholds: Map<String, dynamic>.from(_cvConfig![item.trackedKey] as Map),
    );
  }

  Future<void> _finishExercise() async {
    if (!_tracker.isActive) return;
    setState(() => _busy = true);
    try {
      final item = _items[_index];
      final result = await _tracker.finish();
      _efforts.add({
        'trackedKey': item.trackedKey,
        'setsCompleted': item.sets,
        'correctReps': result.correctReps,
        'wrongReps': result.wrongReps,
        'mistakes': result.mistakes
            .map(
              (value) => {
                'categoryKey': value.categoryKey,
                'count': value.count,
              },
            )
            .toList(),
      });
      if (kDebugMode) debugPrint('Completed CV effort=${_efforts.last}');
      if (_index < _items.length - 1) {
        _index++;
        await _startCurrent();
      } else {
        final saved = await FitGuardRepository.instance.submitTrackedSession(
          dayFocus: widget.day.focus,
          startedAt: _startedAt!,
          endedAt: DateTime.now(),
          efforts: _efforts,
        );
        if (mounted) await _showSummary(saved);
      }
    } catch (error) {
      _error(
        isOfflineError(error)
            ? 'No internet connection. The workout could not be saved.'
            : 'Couldn’t save this workout. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showSummary(SessionResult result) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Workout complete'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total reps: ${result.totalReps}'),
          Text('Correct reps: ${result.correctReps}'),
          Text('Wrong reps: ${result.wrongReps}'),
          Text('Backend accuracy: ${(result.accuracy * 100).round()}%'),
          if (result.riskAlert != null)
            Text(
              '${result.riskAlert!.region}: ${result.riskAlert!.cue}',
              style: const TextStyle(color: AppColors.warning),
            ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () {
            Navigator.pop(context);
            Navigator.pop(context);
          },
          child: const Text('Done'),
        ),
      ],
    ),
  );

  void _error(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  String _cameraErrorMessage(Object error) {
    if (error is CameraException) {
      if (error.code == 'CameraAccessDenied' ||
          error.code == 'CameraAccessDeniedWithoutPrompt') {
        return 'Camera permission is required. Enable it in app settings.';
      }
      return 'The camera is unavailable or already being used.';
    }
    if (error is ApiError) return error.message;
    return 'Camera coaching could not start. Please try again.';
  }

  @override
  Widget build(BuildContext context) {
    final item = _items.isEmpty ? null : _items[_index];
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.day.focus),
        actions: [
          AnimatedBuilder(
            animation: _tracker,
            builder: (context, _) => IconButton(
              tooltip: _tracker.voiceCoachingEnabled
                  ? 'Mute coach voice'
                  : 'Turn on coach voice',
              icon: Icon(
                _tracker.voiceCoachingEnabled
                    ? Icons.volume_up_outlined
                    : Icons.volume_off_outlined,
              ),
              onPressed: _tracker.toggleVoiceCoaching,
            ),
          ),
          IconButton(
            tooltip: 'Switch camera (front/back)',
            icon: const Icon(Icons.cameraswitch_outlined),
            onPressed: _flipCamera,
          ),
          IconButton(
            tooltip: 'Upload a video to analyze',
            icon: const Icon(Icons.video_library_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) =>
                    VideoTesterScreen(initialTrackedKey: item?.trackedKey),
              ),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            if (item != null) ...[
              Text(
                '${_index + 1}/${_items.length} - ${item.exerciseName}',
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: AnimatedBuilder(
                  animation: _tracker,
                  builder: (context, _) => Column(
                    children: [
                      if (_tracker.isActive || _tracker.isStarting)
                        Expanded(
                          child: Center(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: OnDeviceCameraPreview(
                                controller: _tracker,
                              ),
                            ),
                          ),
                        )
                      else
                        const Spacer(),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _metric(
                            'CORRECT',
                            _tracker.correctReps,
                            AppColors.success,
                          ),
                          _metric(
                            'ERRORS',
                            _tracker.wrongReps,
                            AppColors.error,
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Text(_tracker.feedback, textAlign: TextAlign.center),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _busy || _tracker.isStarting
                              ? null
                              : _tracker.isActive
                              ? _finishExercise
                              : _start,
                          icon: Icon(
                            _tracker.isActive ? Icons.check : Icons.videocam,
                          ),
                          label: Text(
                            !_tracker.isActive
                                ? 'Start Workout'
                                : _index == _items.length - 1
                                ? 'Finish Workout'
                                : 'Next Exercise',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ] else
              const Center(child: Text('No tracked exercises in this day.')),
            if (_busy) const LinearProgressIndicator(),
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, int value, Color color) => Column(
    children: [
      Text(
        '$value',
        style: TextStyle(
          color: color,
          fontSize: 38,
          fontWeight: FontWeight.bold,
        ),
      ),
      Text(label),
    ],
  );
}
