import 'dart:typed_data';

enum LumaPixelFormat { yuv, bgra }

// 카메라 평면의 행 패딩을 건너뛰고 밝기 픽셀만 연속 배열로 만든다.
Uint8List extractLuma({
  required Uint8List bytes,
  required int width,
  required int height,
  required int bytesPerRow,
  required LumaPixelFormat format,
  int bytesPerPixel = 4,
}) {
  if (width <= 0 || height <= 0 || bytesPerRow <= 0) {
    throw const FormatException('카메라 프레임 크기가 올바르지 않습니다.');
  }
  final output = Uint8List(width * height);
  switch (format) {
    case LumaPixelFormat.yuv:
      if (bytesPerRow < width || bytes.length < bytesPerRow * height) {
        throw const FormatException('Y 평면 크기가 올바르지 않습니다.');
      }
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          output[y * width + x] = bytes[y * bytesPerRow + x];
        }
      }
    case LumaPixelFormat.bgra:
      if (bytesPerPixel < 4 ||
          bytesPerRow < width * bytesPerPixel ||
          bytes.length < bytesPerRow * height) {
        throw const FormatException('BGRA 평면 크기가 올바르지 않습니다.');
      }
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final offset = y * bytesPerRow + x * bytesPerPixel;
          final b = bytes[offset];
          final g = bytes[offset + 1];
          final r = bytes[offset + 2];
          output[y * width + x] = (77 * r + 150 * g + 29 * b) >> 8;
        }
      }
  }
  return output;
}
