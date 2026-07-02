import 'package:camera/camera.dart';
import 'package:fit_guard_app/Core/constants/api_endpoints.dart';
import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/form_checking.dart';
import 'package:fit_guard_app/Core/network/api_error.dart';
import 'package:fit_guard_app/Core/utils/pref_helpers.dart';
import 'package:fit_guard_app/features/fitguard/data/fitguard_repository.dart';
import 'package:fit_guard_app/features/fitguard/models/fitguard_models.dart';
import 'package:fit_guard_app/presentation/screens/workouts/exercise_how_to_screen.dart';
import 'package:fit_guard_app/presentation/screens/workouts/on_device_form_tracking.dart';
import 'package:fit_guard_app/shared/loading_states.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';

class ExerciseDetailScreen extends StatefulWidget {
  final ExerciseCatalogItem exercise;
  final PlanExerciseItem planItem;
  final String dayFocus;
  const ExerciseDetailScreen({
    super.key,
    required this.exercise,
    required this.planItem,
    required this.dayFocus,
  });
  @override
  State<ExerciseDetailScreen> createState() => _ExerciseDetailScreenState();
}

class _ExerciseDetailScreenState extends State<ExerciseDetailScreen> {
  final OnDeviceFormTrackingController _tracker =
      OnDeviceFormTrackingController();
  DateTime? _startedAt;
  bool _busy = false;
  int _tab = 0; // 0 = Workout, 1 = How to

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

  Future<void> _startTracked() async {
    final key = widget.exercise.trackedKey.trim();
    if (!widget.exercise.isTracked ||
        key.isEmpty ||
        !FormEngineFactory.isTracked(key)) {
      _error('This exercise has no valid trackedKey.');
      return;
    }
    setState(() => _busy = true);
    try {
      final allConfig = await FitGuardRepository.instance.getCvConfig();
      if (allConfig[key] is! Map) {
        throw ApiError(message: 'No CV configuration exists for $key.');
      }
      final config = Map<String, dynamic>.from(allConfig[key] as Map);
      if (kDebugMode) debugPrint('Starting FormEngine for trackedKey=$key');
      await _tracker.start(trackedKey: key, thresholds: config);
      _startedAt = DateTime.now();
    } catch (error, stackTrace) {
      if (kDebugMode) {
        debugPrint('Camera coach start failed: $error\n$stackTrace');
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

  Future<void> _finishTracked() async {
    final startedAt = _startedAt;
    if (!_tracker.isActive || startedAt == null) return;
    setState(() => _busy = true);
    try {
      final result = await _tracker.finish();
      final payload = {
        'trackedKey': widget.exercise.trackedKey,
        'setsCompleted': widget.planItem.sets,
        'correctReps': result.correctReps,
        'wrongReps': result.wrongReps,
        'mistakes': result.mistakes
            .map(
              (item) => {'categoryKey': item.categoryKey, 'count': item.count},
            )
            .toList(),
      };
      if (kDebugMode) debugPrint('Workout effort payload=$payload');
      final saved = await FitGuardRepository.instance.submitTrackedSession(
        dayFocus: widget.dayFocus,
        startedAt: startedAt,
        endedAt: DateTime.now(),
        efforts: [payload],
      );
      if (mounted) await _summary(saved);
    } catch (error) {
      _error(
        isOfflineError(error)
            ? 'No internet connection. The session could not be saved.'
            : 'Couldn’t save this session. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _completeGuided() async {
    setState(() => _busy = true);
    try {
      final saved = await FitGuardRepository.instance.markGuidedComplete(
        dayFocus: widget.dayFocus,
        trackedKey: widget.exercise.trackedKey,
      );
      if (mounted) await _summary(saved);
    } catch (error) {
      _error(
        isOfflineError(error)
            ? 'No internet connection. The session could not be saved.'
            : 'Couldn’t save this session. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _summary(SessionResult result) => showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Session saved'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Total reps: ${result.totalReps}'),
          Text('Correct: ${result.correctReps}'),
          Text('Wrong: ${result.wrongReps}'),
          Text('Backend accuracy: ${(result.accuracy * 100).round()}%'),
          if (result.riskAlert != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              color: AppColors.warning.withValues(alpha: .16),
              child: Text(
                '${result.riskAlert!.region}: ${result.riskAlert!.cue}',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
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
    if (error is ApiError && error.message.contains('CV configuration')) {
      return 'Form tracking is not configured for this exercise.';
    }
    return 'Could not start camera coach. Please try again.';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    appBar: AppBar(
      backgroundColor: AppColors.background,
      foregroundColor: AppColors.textPrimary,
      title: Text(widget.exercise.name),
      actions: [
        if (widget.exercise.isTracked)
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
        if (widget.exercise.isTracked)
          AnimatedBuilder(
            animation: _tracker,
            builder: (context, _) => (_tracker.isActive || _tracker.isStarting)
                ? IconButton(
                    tooltip: 'Switch camera (front/back)',
                    icon: const Icon(Icons.cameraswitch_outlined),
                    onPressed: _tracker.isSwitching ? null : _flipCamera,
                  )
                : const SizedBox.shrink(),
          ),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: SegmentedButton<int>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(
                value: 0,
                icon: Icon(Icons.fitness_center),
                label: Text('Workout'),
              ),
              ButtonSegment(
                value: 1,
                icon: Icon(Icons.menu_book_outlined),
                label: Text('How to'),
              ),
            ],
            selected: {_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
          ),
        ),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: [
              ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  if (widget.exercise.demoMediaId != null)
                    _DemoPreview(mediaId: widget.exercise.demoMediaId!),
                  Wrap(
                    spacing: 8,
                    children: [
                      Chip(label: Text(widget.exercise.type.toUpperCase())),
                      Chip(
                        label: Text(
                          '${widget.planItem.sets} x ${widget.planItem.reps}',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Instructions',
                    style: TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.exercise.instructions,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                  if (widget.exercise.isTracked) ...[
                    const SizedBox(height: 22),
                    AnimatedBuilder(
                      animation: _tracker,
                      builder: (context, _) => Column(
                        children: [
                          if (_tracker.isActive || _tracker.isStarting) ...[
                            ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: OnDeviceCameraPreview(
                                controller: _tracker,
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          Container(
                            padding: const EdgeInsets.all(18),
                            color: AppColors.cardBackground,
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceAround,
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
                                const SizedBox(height: 12),
                                Text(
                                  _tracker.feedback,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    color: AppColors.secondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              onPressed: _busy || _tracker.isStarting
                                  ? null
                                  : _tracker.isActive
                                  ? _finishTracked
                                  : _startTracked,
                              icon: Icon(
                                _tracker.isActive ? Icons.stop : Icons.videocam,
                              ),
                              label: Text(
                                _tracker.isActive
                                    ? 'Finish Session'
                                    : 'Start Camera Coach',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 22),
                    FilledButton.icon(
                      onPressed: _busy ? null : _completeGuided,
                      icon: const Icon(Icons.check_circle_outline),
                      label: const Text('Mark Complete'),
                    ),
                  ],
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.only(top: 12),
                      child: LinearProgressIndicator(),
                    ),
                ],
              ),
              ExerciseHowToView(exercise: widget.exercise),
            ],
          ),
        ),
      ],
    ),
  );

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
      Text(label, style: const TextStyle(color: AppColors.textSecondary)),
    ],
  );
}

class _DemoPreview extends StatefulWidget {
  final String mediaId;
  const _DemoPreview({required this.mediaId});

  @override
  State<_DemoPreview> createState() => _DemoPreviewState();
}

class _DemoPreviewState extends State<_DemoPreview> {
  VideoPlayerController? _controller;
  String? _token;
  bool _loading = true;
  bool _videoFailed = false;

  String get _url => '${ApiEndpoints.baseUrl}media/${widget.mediaId}';

  Map<String, String> get _headers => {
    if ((_token ?? '').isNotEmpty) 'Authorization': 'Bearer $_token',
  };

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    _token = await PrefHelper.getToken();
    final controller = VideoPlayerController.networkUrl(
      Uri.parse(_url),
      httpHeaders: _headers,
    );
    try {
      await controller.initialize();
      await controller.setLooping(false);
      _controller = controller;
      await controller.play();
    } catch (_) {
      await controller.dispose();
      _videoFailed = true;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _openFullscreen() async {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => _FullscreenVideoPage(controller: controller),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 16),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: Colors.black,
      borderRadius: BorderRadius.circular(8),
    ),
    child: _loading
        ? const AspectRatio(
            aspectRatio: 16 / 9,
            child: Center(child: CircularProgressIndicator()),
          )
        : _videoFailed
        ? AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.network(
              _url,
              headers: _headers,
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => const Center(
                child: Text(
                  'Exercise demo could not be played.',
                  style: TextStyle(color: Colors.white),
                ),
              ),
            ),
          )
        : _VideoSurface(
            controller: _controller!,
            onFullscreen: _openFullscreen,
          ),
  );
}

class _VideoSurface extends StatefulWidget {
  final VideoPlayerController controller;
  final VoidCallback onFullscreen;

  const _VideoSurface({required this.controller, required this.onFullscreen});

  @override
  State<_VideoSurface> createState() => _VideoSurfaceState();
}

class _VideoSurfaceState extends State<_VideoSurface> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _togglePlayback() async {
    final controller = widget.controller;
    if (controller.value.position >= controller.value.duration) {
      await controller.seekTo(Duration.zero);
      await controller.play();
    } else if (controller.value.isPlaying) {
      await controller.pause();
    } else {
      await controller.play();
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final ratio = controller.value.aspectRatio > 0
        ? controller.value.aspectRatio
        : 16 / 9;
    return AspectRatio(
      aspectRatio: ratio,
      child: Stack(
        fit: StackFit.expand,
        children: [
          ColoredBox(
            color: Colors.black,
            child: Center(
              child: AspectRatio(
                aspectRatio: ratio,
                child: VideoPlayer(controller),
              ),
            ),
          ),
          Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: _togglePlayback,
              child: Center(
                child: AnimatedOpacity(
                  opacity: controller.value.isPlaying ? 0 : 1,
                  duration: const Duration(milliseconds: 180),
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                      color: Colors.black.withValues(alpha: 0.58),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      controller.value.position >= controller.value.duration
                          ? Icons.replay_rounded
                          : Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 10,
            right: 6,
            bottom: 4,
            child: Row(
              children: [
                Expanded(
                  child: VideoProgressIndicator(
                    controller,
                    allowScrubbing: true,
                    colors: const VideoProgressColors(
                      playedColor: AppColors.primary,
                      bufferedColor: Colors.white54,
                      backgroundColor: Colors.white24,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Full screen',
                  onPressed: widget.onFullscreen,
                  icon: const Icon(
                    Icons.fullscreen_rounded,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FullscreenVideoPage extends StatefulWidget {
  final VideoPlayerController controller;

  const _FullscreenVideoPage({required this.controller});

  @override
  State<_FullscreenVideoPage> createState() => _FullscreenVideoPageState();
}

class _FullscreenVideoPageState extends State<_FullscreenVideoPage> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations(const [
      DeviceOrientation.portraitUp,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations(const [DeviceOrientation.portraitUp]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ratio = widget.controller.value.aspectRatio > 0
        ? widget.controller.value.aspectRatio
        : 16 / 9;
    return PopScope(
      onPopInvokedWithResult: (_, __) {},
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            Center(
              child: AspectRatio(
                aspectRatio: ratio,
                child: _VideoSurface(
                  controller: widget.controller,
                  onFullscreen: () => Navigator.pop(context),
                ),
              ),
            ),
            Positioned(
              top: 12,
              left: 12,
              child: SafeArea(
                child: IconButton.filled(
                  tooltip: 'Close full screen',
                  onPressed: () => Navigator.pop(context),
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.58),
                  ),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
