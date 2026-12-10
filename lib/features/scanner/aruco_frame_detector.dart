import 'dart:math';
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;

import '../../models/marker_observation.dart';
import 'camera_luma.dart';

// 두 운영체제의 카메라 프레임을 회색조로 바꿔 같은 ArUco 검출기에 전달한다.
class ArucoFrameDetector {
  ArucoFrameDetector()
    : _dictionary = cv.ArucoDictionary.predefined(
        cv.PredefinedDictionaryType.DICT_4X4_50,
      ),
      _parameters = cv.ArucoDetectorParameters.empty() {
    _detector = cv.ArucoDetector.create(_dictionary, _parameters);
  }

  final cv.ArucoDictionary _dictionary;
  final cv.ArucoDetectorParameters _parameters;
  late final cv.ArucoDetector _detector;

  Future<List<MarkerObservation>> detect(CameraImage image, DateTime at) {
    return detectGray(cameraLuma(image), image.width, image.height, at);
  }

  // 저장된 회색조 프레임도 같은 경로로 검사할 수 있어 검출기를 독립 검증한다.
  Future<List<MarkerObservation>> detectGray(
    Uint8List pixels,
    int width,
    int height,
    DateTime at,
  ) async {
    final mat = cv.Mat.fromList(height, width, cv.MatType.CV_8UC1, pixels);
    try {
      final (corners, ids, rejected) = await _detector.detectMarkersAsync(mat);
      try {
        return List.generate(ids.length, (index) {
          final points = corners[index];
          return MarkerObservation(
            id: ids[index],
            corners: List.generate(
              points.length,
              (corner) => Point<double>(points[corner].x, points[corner].y),
            ),
            observedAt: at,
          );
        });
      } finally {
        corners.dispose();
        ids.dispose();
        rejected.dispose();
      }
    } finally {
      mat.dispose();
    }
  }

  void dispose() {
    _detector.dispose();
    _parameters.dispose();
    _dictionary.dispose();
  }
}

// CameraImage의 플랫폼 형식을 순수 Dart 밝기 변환 함수에 연결한다.
Uint8List cameraLuma(CameraImage image) {
  if (image.planes.isEmpty) {
    throw const FormatException('카메라 프레임이 비어 있습니다.');
  }
  final format = switch (image.format.group) {
    ImageFormatGroup.yuv420 || ImageFormatGroup.nv21 => LumaPixelFormat.yuv,
    ImageFormatGroup.bgra8888 => LumaPixelFormat.bgra,
    _ => throw FormatException('지원하지 않는 카메라 형식: ${image.format.group}'),
  };
  final plane = image.planes.first;
  return extractLuma(
    bytes: plane.bytes,
    width: image.width,
    height: image.height,
    bytesPerRow: plane.bytesPerRow,
    bytesPerPixel: plane.bytesPerPixel ?? 4,
    format: format,
  );
}
