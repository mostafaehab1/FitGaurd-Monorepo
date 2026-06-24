import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' show Size;

import 'package:camera/camera.dart';
import 'package:flutter/foundation.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart'
    as mlkit;

import '../models/pose_landmark.dart';

/// Service for detecting body pose from camera frames using on-device MediaPipe Pose
class PoseDetectorService {
  late mlkit.PoseDetector _poseDetector;
  bool _isInitialized = false;

  /// Initialize the pose detector
  Future<void> initialize() async {
    if (_isInitialized) return;

    final options = mlkit.PoseDetectorOptions(
      mode: mlkit.PoseDetectionMode.stream,
      // Use accurate mode for better detection (but slightly slower)
      // For real-time on mobile, may want to use fast mode in production
    );

    _poseDetector = mlkit.PoseDetector(options: options);
    _isInitialized = true;
  }

  /// Detect pose from a camera frame
  /// Returns Pose with 33 landmarks, or null if detection fails
  Future<Pose?> detectPoseFromCameraImage(
    CameraImage image, {
    required int rotationDegrees,
  }) async {
    if (!_isInitialized) await initialize();

    try {
      final rotation = mlkit.InputImageRotationValue.fromRawValue(
        rotationDegrees,
      );
      if (rotation == null) return null;

      final mlkit.InputImage inputImage;
      if (Platform.isIOS) {
        // iOS delivers a single BGRA8888 plane.
        final inputFormat = mlkit.InputImageFormatValue.fromRawValue(
          image.format.raw,
        );
        if (inputFormat != mlkit.InputImageFormat.bgra8888 ||
            image.planes.length != 1) {
          return null;
        }
        final plane = image.planes.first;
        inputImage = mlkit.InputImage.fromBytes(
          bytes: plane.bytes,
          metadata: mlkit.InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: mlkit.InputImageFormat.bgra8888,
            bytesPerRow: plane.bytesPerRow,
          ),
        );
      } else {
        // Android: build NV21 ourselves so detection works whether the device
        // honors the requested NV21 group (1 plane) or hands back YUV420
        // (3 planes) — many devices do the latter, which the old code rejected.
        final bytes = _toNv21(image);
        if (bytes == null) return null;
        inputImage = mlkit.InputImage.fromBytes(
          bytes: bytes,
          metadata: mlkit.InputImageMetadata(
            size: Size(image.width.toDouble(), image.height.toDouble()),
            rotation: rotation,
            format: mlkit.InputImageFormat.nv21,
            bytesPerRow: image.width, // Y stride in the packed NV21 buffer
          ),
        );
      }

      final poses = await _poseDetector.processImage(inputImage);
      if (poses.isEmpty) return null;

      // ML Kit reports coordinates in the *rotated* (upright) image space, so
      // at 90/270 the effective width/height are swapped. Normalize against the
      // upright dimensions to match MediaPipe's convention (and keep aspect
      // ratio consistent for the form engines and the overlay).
      final swapped = rotationDegrees == 90 || rotationDegrees == 270;
      final srcW = (swapped ? image.height : image.width).toDouble();
      final srcH = (swapped ? image.width : image.height).toDouble();
      return Pose.fromMlkit(poses[0], sourceWidth: srcW, sourceHeight: srcH);
    } catch (e) {
      if (kDebugMode) debugPrint('PoseDetectorService error: $e');
      return null;
    }
  }

  /// Packs a [CameraImage] into an NV21 byte buffer. Handles both a ready
  /// single NV21 plane and a 3-plane YUV420_888 buffer. Returns null on an
  /// unexpected layout.
  Uint8List? _toNv21(CameraImage image) {
    final planes = image.planes;
    if (planes.length == 1) return planes.first.bytes; // already NV21
    if (planes.length < 3) return null;

    final width = image.width;
    final height = image.height;
    final chromaW = (width + 1) ~/ 2;
    final chromaH = (height + 1) ~/ 2;
    final out = Uint8List(width * height + 2 * chromaW * chromaH);

    // Y plane
    final y = planes[0];
    final yRowStride = y.bytesPerRow;
    final yPixelStride = y.bytesPerPixel ?? 1;
    var o = 0;
    for (var row = 0; row < height; row++) {
      var i = row * yRowStride;
      for (var col = 0; col < width; col++) {
        out[o++] = y.bytes[i];
        i += yPixelStride;
      }
    }

    // Interleaved V,U (NV21 chroma order)
    final u = planes[1];
    final v = planes[2];
    final uvPixelStride = u.bytesPerPixel ?? 2;
    for (var row = 0; row < chromaH; row++) {
      var ui = row * u.bytesPerRow;
      var vi = row * v.bytesPerRow;
      for (var col = 0; col < chromaW; col++) {
        out[o++] = v.bytes[vi];
        out[o++] = u.bytes[ui];
        ui += uvPixelStride;
        vi += uvPixelStride;
      }
    }
    return out;
  }

  /// Detect a pose from a still image file (used by the video tester).
  /// [width]/[height] are the frame's pixel dimensions, used to normalize the
  /// landmarks into 0..1 space the same way the camera path does.
  Future<Pose?> detectPoseFromImageFile(
    String path, {
    required int width,
    required int height,
  }) async {
    if (!_isInitialized) await initialize();
    try {
      final inputImage = mlkit.InputImage.fromFilePath(path);
      final poses = await _poseDetector.processImage(inputImage);
      if (poses.isEmpty) return null;
      return Pose.fromMlkit(
        poses.first,
        sourceWidth: width.toDouble(),
        sourceHeight: height.toDouble(),
      );
    } catch (e) {
      if (kDebugMode) debugPrint('detectPoseFromImageFile error: $e');
      return null;
    }
  }

  /// Dispose resources
  Future<void> dispose() async {
    if (_isInitialized) {
      await _poseDetector.close();
      _isInitialized = false;
    }
  }

  bool get isInitialized => _isInitialized;
}
