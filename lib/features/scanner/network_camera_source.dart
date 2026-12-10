import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

// 네트워크 카메라가 보내는 JPEG 바이트를 스트림 경계와 무관하게 꺼낸다.
class JpegFrameExtractor {
  static const maxBufferedBytes = 4 * 1024 * 1024;
  final List<int> _pending = [];

  List<Uint8List> add(List<int> bytes) {
    _pending.addAll(bytes);
    final frames = <Uint8List>[];
    while (true) {
      final start = _find(0xff, 0xd8, 0);
      if (start < 0) {
        // SOI 첫 바이트가 다음 네트워크 청크에 걸칠 수 있다.
        final trailingFF = _pending.isNotEmpty && _pending.last == 0xff;
        _pending.clear();
        if (trailingFF) _pending.add(0xff);
        return frames;
      }
      if (start > 0) _pending.removeRange(0, start);
      final end = _find(0xff, 0xd9, 2);
      if (end < 0) {
        if (_pending.length > maxBufferedBytes) {
          _pending.clear();
          throw const FormatException('카메라 프레임이 4MB를 넘었습니다.');
        }
        return frames;
      }
      frames.add(Uint8List.fromList(_pending.sublist(0, end + 2)));
      _pending.removeRange(0, end + 2);
    }
  }

  int _find(int first, int second, int from) {
    for (var i = from; i < _pending.length - 1; i++) {
      if (_pending[i] == first && _pending[i + 1] == second) return i;
    }
    return -1;
  }
}

class NetworkCameraSource {
  NetworkCameraSource(this.uri, {this.onStatus}) {
    if (!{'http', 'https'}.contains(uri.scheme) || uri.host.isEmpty) {
      throw const FormatException('HTTP(S) MJPEG 또는 JPEG 주소를 입력해 주세요.');
    }
    if (uri.userInfo.isNotEmpty) {
      throw const FormatException('주소에 비밀번호를 넣는 방식은 지원하지 않습니다.');
    }
    if (uri.scheme == 'http' && Platform.isAndroid) {
      throw const FormatException('Android는 HTTPS 카메라 주소만 지원합니다.');
    }
    if (uri.scheme == 'http' && !_isLocalHost(uri.host)) {
      throw const FormatException('암호화되지 않은 HTTP는 로컬 카메라 주소만 허용합니다.');
    }
  }

  final Uri uri;
  final void Function(String)? onStatus;
  final HttpClient _client = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8);
  bool _closed = false;

  // MJPEG는 한 연결을 계속 읽고, 단일 JPEG 주소는 일정 간격으로 다시 요청한다.
  Stream<Uint8List> frames() async* {
    var connected = false;
    while (!_closed) {
      try {
        if (!connected) onStatus?.call('연결 중');
        final request = await _client
            .getUrl(uri)
            .timeout(const Duration(seconds: 8));
        request.followRedirects = false;
        final response = await request.close().timeout(
          const Duration(seconds: 8),
        );
        if (response.statusCode != HttpStatus.ok) {
          throw HttpException('HTTP ${response.statusCode}');
        }
        final type = response.headers.contentType?.mimeType.toLowerCase() ?? '';
        if (type.startsWith('multipart/')) {
          final extractor = JpegFrameExtractor();
          await for (final chunk in response.timeout(
            const Duration(seconds: 8),
          )) {
            if (_closed) break;
            for (final frame in extractor.add(chunk)) {
              connected = true;
              onStatus?.call('연결됨');
              yield frame;
            }
          }
          if (!_closed) throw const HttpException('영상 연결이 종료됐습니다.');
        } else {
          final builder = BytesBuilder(copy: false);
          await for (final chunk in response.timeout(
            const Duration(seconds: 8),
          )) {
            builder.add(chunk);
            if (builder.length > JpegFrameExtractor.maxBufferedBytes) {
              throw const FormatException('카메라 사진이 4MB를 넘었습니다.');
            }
          }
          final frame = builder.takeBytes();
          if (frame.length < 4 ||
              frame[0] != 0xff ||
              frame[1] != 0xd8 ||
              frame[frame.length - 2] != 0xff ||
              frame.last != 0xd9) {
            throw const FormatException('JPEG 영상 주소가 아닙니다.');
          }
          if (_closed) break;
          connected = true;
          onStatus?.call('연결됨');
          yield frame;
          await Future<void>.delayed(const Duration(milliseconds: 250));
        }
      } catch (error) {
        if (_closed) break;
        connected = false;
        onStatus?.call('재연결 중 · $error');
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
  }

  void close() {
    _closed = true;
    _client.close(force: true);
  }

  bool _isLocalHost(String host) {
    if (host == 'localhost' || host.endsWith('.local') || !host.contains('.')) {
      return true;
    }
    final ip = InternetAddress.tryParse(host);
    if (ip == null) return false;
    if (ip.isLoopback || ip.isLinkLocal) return true;
    if (ip.type == InternetAddressType.IPv4) {
      final b = ip.rawAddress;
      return b[0] == 10 ||
          (b[0] == 172 && b[1] >= 16 && b[1] <= 31) ||
          (b[0] == 192 && b[1] == 168);
    }
    return false;
  }
}
