import 'dart:async';
import 'dart:io';

import 'package:physical_trigger/features/scanner/network_camera_source.dart';

Future<void> main() async {
  // 네트워크 청크 경계가 JPEG 시작·끝 바이트를 가로질러도 두 장을 꺼낸다.
  final extractor = JpegFrameExtractor();
  assert(extractor.add([0, 1, 0xff]).isEmpty);
  assert(extractor.add([0xd8, 2, 3, 0xff]).isEmpty);
  final parsed = extractor.add([0xd9, 0xff, 0xd8, 4, 0xff, 0xd9]);
  assert(parsed.length == 2);
  assert(parsed.first.join(',') == '255,216,2,3,255,217');

  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final serving = () async {
    await for (final request in server) {
      if (request.uri.path == '/snapshot') {
        request.response.headers.contentType = ContentType('image', 'jpeg');
        request.response.add([0xff, 0xd8, 7, 0xff, 0xd9]);
      } else {
        request.response.headers.contentType = ContentType.parse(
          'multipart/x-mixed-replace; boundary=frame',
        );
        request.response.add([13, 10, 0xff, 0xd8, 1, 0xff, 0xd9]);
        request.response.add([13, 10, 0xff, 0xd8, 2, 0xff, 0xd9]);
      }
      await request.response.close();
    }
  }();
  try {
    final base = 'http://127.0.0.1:${server.port}';
    final snapshot = NetworkCameraSource(Uri.parse('$base/snapshot'));
    final one = await snapshot.frames().first.timeout(
      const Duration(seconds: 5),
    );
    snapshot.close();
    assert(one[2] == 7);

    final stream = NetworkCameraSource(Uri.parse('$base/stream'));
    final two = await stream
        .frames()
        .take(2)
        .toList()
        .timeout(const Duration(seconds: 5));
    stream.close();
    assert(two.length == 2 && two[0][2] == 1 && two[1][2] == 2);
    stdout.writeln('JPEG snapshot and MJPEG stream passed');
  } finally {
    await server.close(force: true);
    await serving;
  }
}
