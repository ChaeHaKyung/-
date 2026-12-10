import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:physical_trigger/features/scanner/camera_luma.dart';

void main() {
  test('Y 평면의 행 패딩을 제외하고 픽셀만 복사한다', () {
    final bytes = Uint8List.fromList([10, 20, 255, 255, 30, 40, 255, 255]);
    expect(
      extractLuma(
        bytes: bytes,
        width: 2,
        height: 2,
        bytesPerRow: 4,
        format: LumaPixelFormat.yuv,
      ),
      [10, 20, 30, 40],
    );
  });

  test('BGRA 픽셀을 밝기로 변환한다', () {
    final bytes = Uint8List.fromList([0, 0, 255, 255, 255, 255, 255, 255]);
    expect(
      extractLuma(
        bytes: bytes,
        width: 2,
        height: 1,
        bytesPerRow: 8,
        format: LumaPixelFormat.bgra,
      ),
      [76, 255],
    );
  });
}
