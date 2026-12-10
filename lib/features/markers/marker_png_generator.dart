import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:opencv_dart/opencv_dart.dart' as cv;

// 스캐너와 같은 DICT_4X4_50 사전에서 마커를 만들고 흰 여백을 붙여 PNG로 변환한다.
class MarkerPngGenerator {
  static const markerPixels = 600;
  static const quietZonePixels = 100;
  static const outputPixels = markerPixels + quietZonePixels * 2;

  Future<Uint8List> generate(int id) async {
    if (id < 0 || id >= 50) {
      throw RangeError.range(id, 0, 49, 'id');
    }
    final dictionary = cv.ArucoDictionary.predefined(
      cv.PredefinedDictionaryType.DICT_4X4_50,
    );
    try {
      final marker = dictionary.generateImageMarker(id, markerPixels);
      try {
        final gray = marker.data;
        final rgba = Uint8List(outputPixels * outputPixels * 4);
        for (var pixel = 0; pixel < outputPixels * outputPixels; pixel++) {
          final offset = pixel * 4;
          rgba[offset] = 255;
          rgba[offset + 1] = 255;
          rgba[offset + 2] = 255;
          rgba[offset + 3] = 255;
        }
        for (var row = 0; row < markerPixels; row++) {
          for (var col = 0; col < markerPixels; col++) {
            final value = gray[row * markerPixels + col];
            final offset =
                ((row + quietZonePixels) * outputPixels +
                    col +
                    quietZonePixels) *
                4;
            rgba[offset] = value;
            rgba[offset + 1] = value;
            rgba[offset + 2] = value;
          }
        }
        final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
        try {
          final descriptor = ui.ImageDescriptor.raw(
            buffer,
            width: outputPixels,
            height: outputPixels,
            pixelFormat: ui.PixelFormat.rgba8888,
          );
          try {
            final codec = await descriptor.instantiateCodec();
            try {
              final frame = await codec.getNextFrame();
              try {
                final encoded = await frame.image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                if (encoded == null) throw StateError('PNG 변환에 실패했습니다.');
                return encoded.buffer.asUint8List();
              } finally {
                frame.image.dispose();
              }
            } finally {
              codec.dispose();
            }
          } finally {
            descriptor.dispose();
          }
        } finally {
          buffer.dispose();
        }
      } finally {
        marker.dispose();
      }
    } finally {
      dictionary.dispose();
    }
  }
}
