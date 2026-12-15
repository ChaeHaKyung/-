import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app_palette.dart';
import '../../core/rules/automation_rule.dart';
import '../scanner/aruco_frame_detector.dart';
import '../scanner/network_camera_source.dart';

typedef RegionSelection = ({DrawnRegion region, RegionInput input});

class RegionPickerPage extends StatefulWidget {
  const RegionPickerPage({
    super.key,
    this.initialRegion,
    this.initialInput = RegionInput.phone,
  });

  final DrawnRegion? initialRegion;
  final RegionInput initialInput;

  @override
  State<RegionPickerPage> createState() => _RegionPickerPageState();
}

class _RegionPickerPageState extends State<RegionPickerPage> {
  static const _networkUrlKey = 'physical_trigger.network_camera_url.v1';
  late RegionInput _source;
  CameraController? _camera;
  NetworkCameraSource? _network;
  ui.Image? _frame;
  Rect? _region;
  Offset? _dragStart;
  String? _error;
  bool _busy = false;
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _source = widget.initialInput;
    final initial = widget.initialRegion;
    if (initial != null) {
      _region = Rect.fromLTRB(
        initial.left,
        initial.top,
        initial.right,
        initial.bottom,
      );
    }
    unawaited(_capture());
  }

  Future<void> _capture() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final next = _source == RegionInput.phone
          ? await _capturePhoneFrame()
          : await _captureNetworkFrame();
      if (_closed || !mounted) {
        next.dispose();
        return;
      }
      final previous = _frame;
      setState(() => _frame = next);
      if (previous != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => previous.dispose());
      }
    } catch (error) {
      if (mounted && !_closed) setState(() => _error = '$error');
    } finally {
      if (mounted && !_closed) setState(() => _busy = false);
    }
  }

  Future<ui.Image> _capturePhoneFrame() async {
    final cameras = await availableCameras();
    if (cameras.isEmpty) throw StateError('카메라를 찾을 수 없습니다.');
    final chosen = cameras.firstWhere(
      (camera) => camera.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first,
    );
    final controller = CameraController(
      chosen,
      ResolutionPreset.medium,
      enableAudio: false,
      imageFormatGroup: ImageFormatGroup.yuv420,
    );
    _camera = controller;
    try {
      await controller.initialize();
      final first = Completer<(Uint8List, int, int)>();
      await controller.startImageStream((image) {
        if (first.isCompleted) return;
        try {
          // 검출기와 동일한 원본 프레임 좌표로 구역을 그리기 위해 밝기 영상을 쓴다.
          first.complete((cameraLuma(image), image.width, image.height));
        } catch (error, stack) {
          first.completeError(error, stack);
        }
      });
      final (gray, width, height) = await first.future.timeout(
        const Duration(seconds: 8),
      );
      return await _grayImage(gray, width, height);
    } finally {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }
      await controller.dispose();
      if (_camera == controller) _camera = null;
    }
  }

  Future<ui.Image> _grayImage(Uint8List gray, int width, int height) async {
    final rgba = Uint8List(gray.length * 4);
    for (var i = 0; i < gray.length; i++) {
      final offset = i * 4;
      rgba[offset] = gray[i];
      rgba[offset + 1] = gray[i];
      rgba[offset + 2] = gray[i];
      rgba[offset + 3] = 255;
    }
    final result = Completer<ui.Image>();
    ui.decodeImageFromPixels(
      rgba,
      width,
      height,
      ui.PixelFormat.rgba8888,
      result.complete,
    );
    return result.future;
  }

  Future<ui.Image> _captureNetworkFrame() async {
    final saved = await SharedPreferencesAsync().getString(_networkUrlKey);
    if (saved == null || saved.isEmpty) {
      throw StateError('먼저 홈의 ‘다른 카메라 연결’에서 영상 주소를 저장해 주세요.');
    }
    final source = NetworkCameraSource(Uri.parse(saved));
    _network = source;
    try {
      final jpeg = await source.frames().first.timeout(
        const Duration(seconds: 10),
      );
      final codec = await ui.instantiateImageCodec(jpeg);
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      source.close();
      if (_network == source) _network = null;
    }
  }

  void _save() {
    final region = _region;
    if (region == null || region.width < 0.03 || region.height < 0.03) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('영상 위에서 충분한 크기의 구역을 그려 주세요.')),
      );
      return;
    }
    Navigator.pop(context, (
      region: DrawnRegion(
        left: region.left,
        top: region.top,
        right: region.right,
        bottom: region.bottom,
      ),
      input: _source,
    ));
  }

  @override
  void dispose() {
    _closed = true;
    _network?.close();
    // 캡처 중인 카메라는 해당 Future의 finally에서 한 번만 정리한다.
    _frame?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final frame = _frame;
    return Scaffold(
      appBar: AppBar(title: const Text('구역 그리기')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '카메라를 고정하고, 상자를 둘 구역을 손가락으로 그려 주세요.',
                style: TextStyle(color: AppPalette.ink, fontSize: 17),
              ),
              const SizedBox(height: 14),
              SegmentedButton<RegionInput>(
                segments: const [
                  ButtonSegment(value: RegionInput.phone, label: Text('이 폰')),
                  ButtonSegment(
                    value: RegionInput.network,
                    label: Text('다른 카메라'),
                  ),
                ],
                selected: {_source},
                onSelectionChanged: _busy
                    ? null
                    : (choice) {
                        final previous = _frame;
                        setState(() {
                          _source = choice.first;
                          _region = null;
                          _frame = null;
                        });
                        if (previous != null) {
                          WidgetsBinding.instance.addPostFrameCallback(
                            (_) => previous.dispose(),
                          );
                        }
                        unawaited(_capture());
                      },
              ),
              const SizedBox(height: 14),
              Expanded(
                child: ColoredBox(
                  color: Colors.black,
                  child: frame == null
                      ? Center(
                          child: Text(
                            _error ?? (_busy ? '카메라 화면을 가져오는 중…' : '화면 없음'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                        )
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final scale = math.min(
                              constraints.maxWidth / frame.width,
                              constraints.maxHeight / frame.height,
                            );
                            final width = frame.width * scale;
                            final height = frame.height * scale;
                            final region = _region;
                            return Center(
                              child: SizedBox(
                                width: width,
                                height: height,
                                child: GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onPanStart: (details) {
                                    final start = _normalized(
                                      details.localPosition,
                                      width,
                                      height,
                                    );
                                    setState(() {
                                      _dragStart = start;
                                      _region = Rect.fromPoints(start, start);
                                    });
                                  },
                                  onPanUpdate: (details) {
                                    final start = _dragStart;
                                    if (start == null) return;
                                    setState(() {
                                      _region = Rect.fromPoints(
                                        start,
                                        _normalized(
                                          details.localPosition,
                                          width,
                                          height,
                                        ),
                                      );
                                    });
                                  },
                                  onPanEnd: (_) => _dragStart = null,
                                  child: Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      RawImage(image: frame, fit: BoxFit.fill),
                                      if (region != null)
                                        Positioned.fromRect(
                                          rect: Rect.fromLTRB(
                                            region.left * width,
                                            region.top * height,
                                            region.right * width,
                                            region.bottom * height,
                                          ),
                                          child: Container(
                                            decoration: BoxDecoration(
                                              color: AppPalette.blue.withValues(
                                                alpha: 0.2,
                                              ),
                                              border: Border.all(
                                                color: AppPalette.blue,
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
              if (_error != null && frame != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: _busy ? null : _capture,
                child: const Text('화면 다시 가져오기'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                onPressed: frame == null || _busy ? null : _save,
                child: const Text('이 구역 사용'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Offset _normalized(Offset point, double width, double height) => Offset(
    (point.dx / width).clamp(0.0, 1.0),
    (point.dy / height).clamp(0.0, 1.0),
  );
}
