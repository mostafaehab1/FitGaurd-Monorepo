import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'package:fit_guard_app/Core/form_checking.dart';

/// Example implementation of form checking in a Flutter screen
/// Shows how to use the FormCheckingManager API for tracking exercises
class ExerciseFormCheckerScreen extends StatefulWidget {
  final CameraDescription camera;
  final String exerciseKey; // e.g., 'bodyweight_squat', 'bicep_curl'

  const ExerciseFormCheckerScreen({
    super.key,
    required this.camera,
    required this.exerciseKey,
  });

  @override
  State<ExerciseFormCheckerScreen> createState() =>
      _ExerciseFormCheckerScreenState();
}

class _ExerciseFormCheckerScreenState extends State<ExerciseFormCheckerScreen> {
  late FormCheckingManager _formChecker;
  late CameraController _cameraController;
  bool _isProcessing = false;
  String _status = 'Initializing...';
  List<String> _feedback = [];

  @override
  void initState() {
    super.initState();
    _initializeFormChecker();
  }

  Future<void> _initializeFormChecker() async {
    try {
      // Initialize the form checking manager
      _formChecker = FormCheckingManager();
      await _formChecker.initialize();

      // Start camera
      _cameraController = CameraController(
        widget.camera,
        ResolutionPreset.medium,
      );
      await _cameraController.initialize();

      // Start form checking session for this exercise
      final success = await _formChecker.start(widget.exerciseKey);

      if (!success) {
        setState(() {
          _status = 'Exercise not supported';
        });
        return;
      }

      setState(() {
        _status = 'Ready to begin';
      });

      // Start streaming frames
      _cameraController.startImageStream(_onFrameAvailable);
    } catch (e) {
      setState(() {
        _status = 'Error: $e';
      });
    }
  }

  void _onFrameAvailable(CameraImage image) {
    if (_isProcessing) return;

    _isProcessing = true;

    // Process frame asynchronously
    _formChecker
        .processFrame(
          image,
          image.width.toDouble(),
          image.height.toDouble(),
          rotationDegrees: 90,
        )
        .then((_) {
          // Update UI with live feedback
          setState(() {
            _feedback = _formChecker.getLiveFeedback();
            final metadata = _formChecker.getSessionMetadata();
            if (metadata != null) {
              _status =
                  'Reps: ${metadata.correctReps} | Errors: ${metadata.wrongReps}';
            }
          });
        })
        .whenComplete(() {
          _isProcessing = false;
        });
  }

  Future<void> _finishSession() async {
    // Stop camera stream
    await _cameraController.stopImageStream();

    // Get results
    final result = _formChecker.finish();

    // Show results
    if (mounted) {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Session Complete'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Correct Reps: ${result.correctReps}'),
              Text('Wrong Reps: ${result.wrongReps}'),
              Text('Total: ${result.totalReps}'),
              const SizedBox(height: 16),
              if (result.mistakes.isNotEmpty) ...[
                const Text('Mistakes:'),
                for (final mistake in result.mistakes)
                  Text('• ${mistake.categoryKey}: ${mistake.count}x'),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                // Here you would typically submit the result to the backend
                _submitResult(result);
              },
              child: const Text('Submit'),
            ),
          ],
        ),
      );
    }
  }

  void _submitResult(FormResult result) {
    // Convert to JSON and send to backend
    final json = result.toJson();
    debugPrint('Submitting result: $json');

    // TODO: POST to /api/workouts/sessions with the result
    // Example:
    // final response = await http.post(
    //   Uri.parse('$backendUrl/api/workouts/sessions'),
    //   headers: {'Content-Type': 'application/json'},
    //   body: jsonEncode({
    //     'trackedKey': widget.exerciseKey,
    //     'totalReps': result.totalReps,
    //     'correctReps': result.correctReps,
    //     'wrongReps': result.wrongReps,
    //     'mistakes': result.mistakes.map((m) => {
    //       'categoryKey': m.categoryKey,
    //       'count': m.count,
    //     }).toList(),
    //   }),
    // );
  }

  @override
  void dispose() {
    _cameraController.dispose();
    _formChecker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_cameraController.value.isInitialized) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(title: Text(widget.exerciseKey)),
      body: Column(
        children: [
          // Camera feed
          Expanded(child: CameraPreview(_cameraController)),
          // Feedback and stats
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.black87,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _status,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                if (_feedback.isNotEmpty)
                  Text(
                    'Feedback: ${_feedback.join(", ")}',
                    style: const TextStyle(color: Colors.yellow, fontSize: 14),
                  ),
              ],
            ),
          ),
          // Control buttons
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                ElevatedButton(
                  onPressed: _finishSession,
                  child: const Text('Finish & Submit'),
                ),
                ElevatedButton(
                  onPressed: () {
                    _formChecker.cancel();
                    Navigator.pop(context);
                  },
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================
// EXAMPLE USAGE IN YOUR APP
// ============================================================

/// Example of how to launch the form checker screen
void launchExerciseFormChecker(BuildContext context, CameraDescription camera) {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => ExerciseFormCheckerScreen(
        camera: camera,
        exerciseKey: 'bodyweight_squat', // Change to any supported exercise
      ),
    ),
  );
}

// Supported exercises:
// - Squat: 'bodyweight_squat', 'leg_press_machine'
// - Curl: 'bicep_curl', 'hammer_curl'
// - Hinge: 'deadlift', 'kettlebell_swing'
// - Lunge: 'lunge'
// - Press: 'pushup', 'chest_press_machine'
// - Pull: 'lat_pulldown', 'seated_row'
// - Hold: 'plank', 'wall_sit'
