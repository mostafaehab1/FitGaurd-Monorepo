import 'dart:async';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/Core/form_checking.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'pose_overlay_painter.dart';

class OnDeviceFormTrackingController extends ChangeNotifier
    with WidgetsBindingObserver {
  final FormCheckingManager _manager = FormCheckingManager();
  final FormCoachCueEngine _cueEngine = FormCoachCueEngine();
  final CoachCuePlayer _cuePlayer = CoachCuePlayer();

  CameraController? _camera;
  CameraDescription? _cameraDescription;
  Timer? _cueClearTimer;
  List<CameraDescription> _cameras = const [];
  CameraLensDirection _lensDirection = CameraLensDirection.back;
  bool _switching = false;
  bool _managerInitialized = false;
  bool _processingFrame = false;
  bool _disposed = false;
  bool _closed = false;
  bool _starting = false;
  bool _active = false;
  bool _changingLifecycle = false;
  int _correctReps = 0;
  int _wrongReps = 0;
  List<String> _feedback = const [];
  CoachCue? _coachCue;
  String _trackedKey = '';
  String _flipMessage = '';

  OnDeviceFormTrackingController() {
    WidgetsBinding.instance.addObserver(this);
  }

  CameraController? get camera => _camera;
  bool get isStarting => _starting;
  bool get isActive => _active;
  bool get isSwitching => _switching;
  bool get isCameraReady => _camera?.value.isInitialized == true;

  /// Latest detected pose (null while searching) — drives the skeleton overlay.
  Pose? get latestPose => _manager.lastPose;

  /// Front-facing cameras are mirrored; the overlay must mirror to match.
  bool get isFrontCamera =>
      _cameraDescription?.lensDirection == CameraLensDirection.front;

  /// Human-readable result of the last [switchCamera] call. The UI surfaces
  /// this in a SnackBar so a flip that does nothing still tells us WHY.
  String get flipMessage => _flipMessage;
  int get correctReps => _correctReps;
  int get wrongReps => _wrongReps;
  bool get voiceCoachingEnabled => _cuePlayer.voiceEnabled;
  String get coachCue => _coachCue?.phrase ?? '';
  bool get coachCueIsCorrection => _coachCue?.isCorrection ?? false;
  String get feedback {
    if (_feedback.isNotEmpty) return _feedback.join('\n');
    if (latestPose == null) return 'Position your full body inside the camera.';
    return _readyFeedbackFor(_trackedKey);
  }

  void toggleVoiceCoaching() {
    _cuePlayer.voiceEnabled = !_cuePlayer.voiceEnabled;
    if (!_cuePlayer.voiceEnabled) unawaited(_cuePlayer.stop());
    _notify();
  }

  Future<void> start({
    required String trackedKey,
    required Map<String, dynamic> thresholds,
  }) async {
    final key = trackedKey.trim();
    if (_disposed || _closed) {
      throw StateError('The camera session has already been closed.');
    }
    if (key.isEmpty || !FormEngineFactory.isTracked(key)) {
      throw StateError('Unsupported tracked exercise: $key');
    }
    if (_starting || _active) return;

    _starting = true;
    _correctReps = 0;
    _wrongReps = 0;
    _feedback = const [];
    _trackedKey = key;
    _setCoachCue(null);
    _cueEngine.reset();
    _notify();

    try {
      if (!_managerInitialized) {
        await _manager.initialize();
        _managerInitialized = true;
      }
      if (_disposed) {
        await _manager.dispose();
        _managerInitialized = false;
        throw StateError('The camera session was closed during startup.');
      }
      await _initializeCamera();
      if (_disposed || _camera == null) {
        throw StateError('The camera session was closed during startup.');
      }

      final supported = await _manager.start(key, thresholds: thresholds);
      if (!supported) {
        throw StateError('No form processor exists for $key');
      }

      _active = true;
      if (kDebugMode) {
        debugPrint(
          'CV session started: trackedKey=$key, '
          'processor=${FormEngineFactory.getProcessorType(key)}',
        );
      }
      await _camera!.startImageStream(_processFrame);
    } catch (_) {
      _manager.cancel();
      _active = false;
      rethrow;
    } finally {
      _starting = false;
      _notify();
    }
  }

  /// Flip between the front and back camera, re-starting the stream if running.
  ///
  /// This never fails *silently*: every exit path sets [flipMessage] so the UI
  /// can tell the user (and us) exactly what happened. It also does NOT bail out
  /// just because a lifecycle transition is mid-flight — it waits it out, which
  /// is the failure mode that left earlier builds "stuck on the back camera".
  Future<void> switchCamera() async {
    if (_disposed) return;
    if (_switching) {
      _flipMessage = 'Already flipping…';
      _notify();
      return;
    }
    _switching = true;
    _flipMessage = 'Flipping…';
    _notify();
    try {
      // Wait out any in-flight start/lifecycle transition instead of silently
      // giving up (the bug that made the flip do nothing on a real phone).
      final deadline = DateTime.now().add(const Duration(seconds: 2));
      while ((_changingLifecycle || _starting) &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 50));
      }

      if (_cameras.isEmpty) {
        _cameras = await availableCameras();
      }
      if (_cameras.isEmpty) {
        _flipMessage = 'No cameras found on this device.';
        return;
      }

      final target = _lensDirection == CameraLensDirection.front
          ? CameraLensDirection.back
          : CameraLensDirection.front;
      if (!_cameras.any((c) => c.lensDirection == target)) {
        final available = _cameras.map((c) => c.lensDirection.name).join(', ');
        _flipMessage = 'No ${target.name} camera here. Available: $available';
        return;
      }

      final previous = _lensDirection;
      _lensDirection = target;

      // Not running yet — just remember the choice for the next start().
      if (!_active) {
        _flipMessage = 'Will use the ${target.name} camera when you start.';
        return;
      }

      await _stopImageStream();
      await _waitForCurrentFrame();
      final old = _camera;
      _camera = null;
      _cameraDescription = null;
      _notify(); // show the loading state during the swap
      try {
        await old?.dispose().timeout(const Duration(seconds: 2));
      } catch (_) {
        // A hung/slow dispose must not deadlock future flips.
      }
      // Let the Android camera HAL release the sensor before reopening, or the
      // re-open throws "camera already in use" on many devices.
      await Future<void>.delayed(const Duration(milliseconds: 250));

      try {
        await _initializeCamera();
      } catch (error) {
        if (kDebugMode) debugPrint('Switch to $target failed: $error');
        _lensDirection = previous; // fall back to the working lens
        try {
          await _initializeCamera();
        } catch (fallbackError) {
          _flipMessage = 'Could not open the ${target.name} camera.';
          if (kDebugMode) debugPrint('Fallback init failed: $fallbackError');
          return;
        }
      }
      if (_active && _camera != null && !_disposed) {
        await _camera!.startImageStream(_processFrame);
      }
      _flipMessage = 'Switched to the ${_lensDirection.name} camera.';
    } catch (error) {
      _flipMessage = 'Flip failed: $error';
      if (kDebugMode) debugPrint('switchCamera error: $error');
    } finally {
      _switching = false;
      _notify();
    }
  }

  Future<void> _initializeCamera() async {
    if (isCameraReady) return;

    if (_cameras.isEmpty) {
      _cameras = await availableCameras();
    }
    final cameras = _cameras;
    if (cameras.isEmpty) throw StateError('No camera is available.');
    var selected = cameras.first;
    for (final camera in cameras) {
      if (camera.lensDirection == _lensDirection) {
        selected = camera;
        break;
      }
    }
    final controller = CameraController(
      selected,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: Platform.isAndroid
          ? ImageFormatGroup.nv21
          : ImageFormatGroup.bgra8888,
    );
    await controller.initialize();
    if (_disposed) {
      await controller.dispose();
      return;
    }
    // Lock the preview to portrait. Without this, tilting the phone mid-rep
    // (e.g. raising an arm during a curl) flips the camera's reported
    // orientation, which swaps the preview aspect ratio and makes the frame
    // visibly grow/shrink. Locking also keeps the ML Kit rotation constant, so
    // rep counting stays consistent.
    try {
      await controller.lockCaptureOrientation(DeviceOrientation.portraitUp);
    } catch (_) {
      // Some devices don't support locking; the preview still works unlocked.
    }
    _camera = controller;
    _cameraDescription = selected;
  }

  void _processFrame(CameraImage image) {
    if (_processingFrame || !_active || _disposed) return;
    _processingFrame = true;
    final rotation = _cameraRotationDegrees();
    // ML Kit reports landmarks in the UPRIGHT frame, so at 90/270 the effective
    // width/height are swapped. The form engines denormalize landmarks with
    // these dims to compute joint angles — they MUST match the upright
    // orientation, otherwise the aspect ratio is distorted and rep counting
    // silently fails even while the overlay looks correct.
    final swapped = rotation == 90 || rotation == 270;
    final frameWidth = (swapped ? image.height : image.width).toDouble();
    final frameHeight = (swapped ? image.width : image.height).toDouble();
    _manager
        .processFrame(image, frameWidth, frameHeight, rotationDegrees: rotation)
        .then((_) {
          if (_disposed || !_active) return;
          final metadata = _manager.getSessionMetadata();
          if (metadata == null) return;
          _correctReps = metadata.correctReps;
          _wrongReps = metadata.wrongReps;
          _feedback = List.unmodifiable(_manager.getLiveFeedback());
          _handleCoachCue();
          _notify();
        })
        .catchError((Object error, StackTrace stackTrace) {
          if (kDebugMode) debugPrint('CV frame processing failed: $error');
        })
        .whenComplete(() => _processingFrame = false);
  }

  Future<FormResult> finish() async {
    if (!_active) throw StateError('No form session is running.');
    await _stopImageStream();
    await _waitForCurrentFrame();
    _active = false;
    final result = _manager.finish();
    _correctReps = result.correctReps;
    _wrongReps = result.wrongReps;
    _trackedKey = '';
    _setCoachCue(null);
    unawaited(_cuePlayer.stop());
    _notify();
    return result;
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _active = false;
    await _stopImageStream();
    await _waitForCurrentFrame();
    _manager.cancel();
    _trackedKey = '';
    _setCoachCue(null);
    unawaited(_cuePlayer.stop());
    await _camera?.dispose();
    _camera = null;
    _cameraDescription = null;
    if (_managerInitialized) await _manager.dispose();
    _managerInitialized = false;
  }

  Future<void> _stopImageStream() async {
    final controller = _camera;
    if (controller?.value.isStreamingImages == true) {
      await controller!.stopImageStream();
    }
  }

  Future<void> _waitForCurrentFrame() async {
    final deadline = DateTime.now().add(const Duration(seconds: 2));
    while (_processingFrame && DateTime.now().isBefore(deadline)) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed || _changingLifecycle || _switching) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      unawaited(_pauseForLifecycle());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_resumeAfterLifecycle());
    }
  }

  Future<void> _pauseForLifecycle() async {
    if (_changingLifecycle) return;
    _changingLifecycle = true;
    try {
      await _stopImageStream();
      await _waitForCurrentFrame();
      await _camera?.dispose();
      _camera = null;
      _cameraDescription = null;
      _notify();
    } finally {
      _changingLifecycle = false;
      if (!_disposed &&
          _active &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_resumeAfterLifecycle());
      }
    }
  }

  Future<void> _resumeAfterLifecycle() async {
    if (_changingLifecycle || !_active || _disposed) return;
    _changingLifecycle = true;
    try {
      await _initializeCamera();
      if (_active && !_disposed) {
        await _camera!.startImageStream(_processFrame);
      }
      _notify();
    } catch (error) {
      if (kDebugMode) debugPrint('Could not resume CV camera: $error');
    } finally {
      _changingLifecycle = false;
    }
  }

  void _handleCoachCue() {
    final cue = _cueEngine.nextCue(
      liveFeedback: _feedback,
      correctReps: _correctReps,
      wrongReps: _wrongReps,
    );
    if (cue == null) return;
    _setCoachCue(cue);
    unawaited(_cuePlayer.play(cue));
  }

  void _setCoachCue(CoachCue? cue) {
    _cueClearTimer?.cancel();
    _coachCue = cue;
    if (cue == null) return;
    _cueClearTimer = Timer(const Duration(seconds: 3), () {
      _coachCue = null;
      _notify();
    });
  }

  String _readyFeedbackFor(String trackedKey) {
    switch (trackedKey) {
      case 'bodyweight_squat':
      case 'leg_press_machine':
        return 'Body detected. Keep hips, knees, and ankles visible, then complete a controlled rep.';
      case 'bicep_curl':
      case 'hammer_curl':
        return 'Body detected. Keep your chest tall and curl with control.';
      case 'deadlift':
      case 'kettlebell_swing':
        return 'Body detected. Keep your chest up and hinge with control.';
      case 'lunge':
        return 'Body detected. Stay upright and complete a controlled lunge.';
      case 'pushup':
      case 'chest_press_machine':
        return 'Body detected. Keep your body aligned and press with control.';
      case 'lat_pulldown':
      case 'seated_row':
        return 'Body detected. Keep your torso stable and pull with control.';
      case 'plank':
      case 'wall_sit':
        return 'Body detected. Hold steady in position.';
      default:
        return 'Body detected. Start the movement with control.';
    }
  }

  int _cameraRotationDegrees() {
    final description = _cameraDescription;
    final controller = _camera;
    if (description == null || controller == null) return 0;
    if (Platform.isIOS) return description.sensorOrientation;

    const orientations = {
      DeviceOrientation.portraitUp: 0,
      DeviceOrientation.landscapeLeft: 90,
      DeviceOrientation.portraitDown: 180,
      DeviceOrientation.landscapeRight: 270,
    };
    // Prefer the locked orientation (we lock to portrait on init) so the angle
    // math matches the locked preview instead of jittering with device tilt.
    final orientation =
        controller.value.lockedCaptureOrientation ??
        controller.value.deviceOrientation;
    final compensation = orientations[orientation] ?? 0;
    if (description.lensDirection == CameraLensDirection.front) {
      return (description.sensorOrientation + compensation) % 360;
    }
    return (description.sensorOrientation - compensation + 360) % 360;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cueClearTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(close());
    super.dispose();
  }
}

class OnDeviceCameraPreview extends StatelessWidget {
  final OnDeviceFormTrackingController controller;

  const OnDeviceCameraPreview({super.key, required this.controller});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final camera = controller.camera;
      if (camera == null || !camera.value.isInitialized) {
        return const AspectRatio(
          aspectRatio: 3 / 4,
          child: ColoredBox(
            color: Colors.black,
            child: Center(child: CircularProgressIndicator()),
          ),
        );
      }
      return AspectRatio(
        aspectRatio: 1 / camera.value.aspectRatio,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CameraPreview(camera),
            CustomPaint(
              painter: PoseOverlayPainter(
                pose: controller.latestPose,
                mirror: controller.isFrontCamera,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
            if (controller.coachCue.isNotEmpty)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: _CoachCueOverlay(
                  text: controller.coachCue,
                  isCorrection: controller.coachCueIsCorrection,
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _CoachCueOverlay extends StatelessWidget {
  final String text;
  final bool isCorrection;

  const _CoachCueOverlay({required this.text, required this.isCorrection});

  @override
  Widget build(BuildContext context) {
    final color = isCorrection ? AppColors.warning : AppColors.success;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.70),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.75)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isCorrection ? Icons.record_voice_over : Icons.check_circle,
              color: color,
              size: 20,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  height: 1.2,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
