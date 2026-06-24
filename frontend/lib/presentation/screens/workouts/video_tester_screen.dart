import 'dart:io';
import 'dart:typed_data';

import 'package:fit_guard_app/Core/form_checking.dart';
import 'package:fit_guard_app/presentation/screens/workouts/pose_overlay_painter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:video_player/video_player.dart';
import 'package:video_thumbnail/video_thumbnail.dart';

/// Dev/testing tool: pick a video of someone doing an exercise, sample its
/// frames, and run them through the SAME on-device pose pipeline the live
/// camera uses. Lets you test rep counting + the overlay on the emulator
/// (where there's no real body) with controlled right/wrong-form footage.
class VideoTesterScreen extends StatefulWidget {
  final String? initialTrackedKey;
  const VideoTesterScreen({super.key, this.initialTrackedKey});

  @override
  State<VideoTesterScreen> createState() => _VideoTesterScreenState();

  /// Tracked exercises that have an on-device form engine.
  static const Map<String, String> exercises = {
    'bicep_curl': 'Bicep Curl',
    'hammer_curl': 'Hammer Curl',
    'bodyweight_squat': 'Bodyweight Squat',
    'leg_press_machine': 'Leg Press',
    'deadlift': 'Deadlift',
    'kettlebell_swing': 'Kettlebell Swing',
    'lunge': 'Lunge',
    'pushup': 'Push-Up',
    'chest_press_machine': 'Chest Press',
    'lat_pulldown': 'Lat Pulldown',
    'seated_row': 'Seated Row',
    'plank': 'Plank',
    'wall_sit': 'Wall Sit',
  };

  /// Sample roughly this many frames per second of video.
  static const int sampleFps = 8;
}

class _VideoTesterScreenState extends State<VideoTesterScreen> {
  late String _trackedKey =
      widget.initialTrackedKey != null &&
          VideoTesterScreen.exercises.containsKey(widget.initialTrackedKey)
      ? widget.initialTrackedKey!
      : VideoTesterScreen.exercises.keys.first;

  bool _processing = false;
  bool _cancelled = false;
  bool _done = false;
  double _progress = 0;
  String _status = '';

  // Live preview while processing.
  Uint8List? _frameBytes;
  double _frameAspect = 3 / 4;
  Pose? _framePose;

  // Running / final results.
  int _correct = 0;
  int _wrong = 0;
  List<Mistake> _mistakes = const [];

  @override
  void dispose() {
    _cancelled = true;
    super.dispose();
  }

  Future<void> _pickAndProcess() async {
    if (_processing) return;
    final picked = await ImagePicker().pickVideo(source: ImageSource.gallery);
    if (picked == null || !mounted) return;

    setState(() {
      _processing = true;
      _cancelled = false;
      _done = false;
      _progress = 0;
      _correct = 0;
      _wrong = 0;
      _mistakes = const [];
      _framePose = null;
      _frameBytes = null;
      _status = 'Reading video…';
    });

    final manager = FormCheckingManager();
    final detector = PoseDetectorService();
    int framesWithPose = 0;
    try {
      await manager.initialize();
      await manager.start(_trackedKey);
      await detector.initialize();

      // Duration via video_player.
      final probe = VideoPlayerController.file(File(picked.path));
      await probe.initialize();
      final durationMs = probe.value.duration.inMilliseconds;
      await probe.dispose();
      if (durationMs <= 0) throw StateError('Could not read the video length.');

      final tmp = await getTemporaryDirectory();
      final stepMs = (1000 / VideoTesterScreen.sampleFps).round();

      for (var t = 0; t <= durationMs && !_cancelled; t += stepMs) {
        final framePath = await VideoThumbnail.thumbnailFile(
          video: picked.path,
          thumbnailPath: tmp.path,
          imageFormat: ImageFormat.JPEG,
          timeMs: t,
          quality: 75,
        );
        if (framePath == null) continue;

        final bytes = await File(framePath).readAsBytes();
        final decoded = img.decodeJpg(bytes);
        if (decoded == null) continue;
        final w = decoded.width, h = decoded.height;

        final pose = await detector.detectPoseFromImageFile(
          framePath,
          width: w,
          height: h,
        );
        if (pose != null) {
          manager.addPose(pose, w.toDouble(), h.toDouble());
          framesWithPose++;
        }

        if (!mounted || _cancelled) break;
        final meta = manager.getSessionMetadata();
        setState(() {
          _frameBytes = bytes;
          _frameAspect = h == 0 ? 3 / 4 : w / h;
          _framePose = pose;
          _correct = meta?.correctReps ?? 0;
          _wrong = meta?.wrongReps ?? 0;
          _progress = (t / durationMs).clamp(0.0, 1.0);
          _status = 'Analyzing… ${(_progress * 100).round()}%';
        });
        await Future<void>.delayed(Duration.zero); // let the UI repaint
      }

      final result = manager.finish();
      if (!mounted) return;
      setState(() {
        _correct = result.correctReps;
        _wrong = result.wrongReps;
        _mistakes = result.mistakes;
        _done = !_cancelled;
        _progress = 1;
        _status = _cancelled
            ? 'Cancelled.'
            : framesWithPose == 0
            ? 'No body was detected in any frame — try a clearer, full-body video.'
            : 'Done — a body was detected in $framesWithPose frames.';
      });
    } catch (error) {
      if (kDebugMode) debugPrint('Video tester failed: $error');
      if (mounted) {
        setState(() => _status = 'Could not process this video: $error');
      }
    } finally {
      await detector.dispose();
      await manager.dispose();
      if (mounted) setState(() => _processing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Video form tester')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Pick a video of someone doing the exercise. Frames are sampled and '
            'run through the same detector as the live camera — so you can test '
            'rep counting and the overlay without a real body in front of the phone.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          DropdownButtonFormField<String>(
            initialValue: _trackedKey,
            decoration: const InputDecoration(
              labelText: 'Exercise',
              border: OutlineInputBorder(),
            ),
            items: VideoTesterScreen.exercises.entries
                .map(
                  (e) => DropdownMenuItem(value: e.key, child: Text(e.value)),
                )
                .toList(),
            onChanged: _processing
                ? null
                : (value) {
                    if (value != null) setState(() => _trackedKey = value);
                  },
          ),
          const SizedBox(height: 16),
          AspectRatio(
            aspectRatio: _frameAspect,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: ColoredBox(
                color: Colors.black,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (_frameBytes != null)
                      Image.memory(
                        _frameBytes!,
                        gaplessPlayback: true,
                        fit: BoxFit.contain,
                      )
                    else
                      const Center(
                        child: Icon(
                          Icons.movie_outlined,
                          size: 64,
                          color: Colors.white24,
                        ),
                      ),
                    if (_frameBytes != null)
                      CustomPaint(
                        painter: PoseOverlayPainter(
                          pose: _framePose,
                          mirror: false,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_processing) ...[
            const SizedBox(height: 12),
            LinearProgressIndicator(value: _progress == 0 ? null : _progress),
          ],
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _metric('CORRECT', _correct, theme.colorScheme.primary),
              _metric('ERRORS', _wrong, Colors.red),
            ],
          ),
          if (_status.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_status, textAlign: TextAlign.center),
          ],
          if (_done && _mistakes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Mistakes', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    ..._mistakes.map(
                      (m) => Text('• ${m.categoryKey}: ${m.count}'),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: _processing ? () => _cancelled = true : _pickAndProcess,
            icon: Icon(_processing ? Icons.stop : Icons.video_library_outlined),
            label: Text(_processing ? 'Cancel' : 'Pick a video & analyze'),
          ),
        ],
      ),
    );
  }

  Widget _metric(String label, int value, Color color) => Column(
    children: [
      Text(
        '$value',
        style: TextStyle(
          color: color,
          fontSize: 34,
          fontWeight: FontWeight.bold,
        ),
      ),
      Text(label),
    ],
  );
}
