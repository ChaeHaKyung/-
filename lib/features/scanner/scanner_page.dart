import 'dart:async';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../../app_palette.dart';
import '../../core/actions/action_dispatcher.dart';
import '../../core/rules/automation_rule.dart';
import '../../core/rules/event_engine.dart';
import '../../models/marker_observation.dart';
import 'aruco_frame_detector.dart';
import 'marker_information_list.dart';

class ScannerPage extends StatefulWidget {
  const ScannerPage({super.key, required this.rules});

  final List<AutomationRule> rules;

  @override
  State<ScannerPage> createState() => _ScannerPageState();
}

class _ScannerPageState extends State<ScannerPage> with WidgetsBindingObserver {
  CameraController? _camera;
  ArucoFrameDetector? _detector;
  late EventEngine _engine;
  final AutomationActionRunner _dispatcher = AutomationActionRunner();
  Future<void>? _pendingFrame;
  bool _processing = false;
  bool _closed = false;
  String? _error;
  Set<int> _visibleIds = {};
  List<MarkerObservation> _observations = [];
  int _frameWidth = 0;
  int _frameHeight = 0;
  String? _lastTriggeredRule;
  String? _lastActionSummary;
  int _eventCount = 0;
  DateTime? _lastProcessedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _engine = EventEngine(widget.rules);
    _openCamera();
  }

  Future<void> _openCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        throw CameraException('NoCamera', '사용할 수 있는 카메라가 없습니다.');
      }
      final camera = cameras.firstWhere(
        (item) => item.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.yuv420,
      );
      await controller.initialize();
      if (_closed || !mounted) {
        await controller.dispose();
        return;
      }
      final detector = ArucoFrameDetector();
      _camera = controller;
      _detector = detector;
      setState(() => _error = null);
      await controller.startImageStream(_onFrame);
    } on CameraException catch (error) {
      if (mounted && !_closed) {
        setState(
          () => _error = error.code == 'CameraAccessDenied'
              ? '카메라 권한을 허용해 주세요.'
              : '카메라를 열 수 없습니다. ${error.description ?? error.code}',
        );
      }
    } catch (error) {
      if (mounted && !_closed) {
        setState(() => _error = '마커 인식을 시작할 수 없습니다. $error');
      }
    }
  }

  void _onFrame(CameraImage image) {
    if (_closed || _processing) return;
    final now = DateTime.now();
    if (_lastProcessedAt != null &&
        now.difference(_lastProcessedAt!) < const Duration(milliseconds: 150)) {
      return;
    }
    _lastProcessedAt = now;
    _processing = true;
    _pendingFrame = _processFrame(image, now);
  }

  Future<void> _processFrame(CameraImage image, DateTime now) async {
    try {
      final observations = await _detector!.detect(image, now);
      if (_closed || !mounted) return;
      final ids = observations.map((item) => item.id).toSet();
      final events = _engine.evaluate(
        observations: observations,
        observedAt: now,
        frameWidth: image.width,
        frameHeight: image.height,
      );
      setState(() {
        _visibleIds = ids;
        _observations = observations;
        _frameWidth = image.width;
        _frameHeight = image.height;
        if (events.isNotEmpty) {
          _eventCount += events.length;
          _lastTriggeredRule = events.last.rule.name;
        }
      });
      for (final event in events) {
        final report = await _dispatcher.execute(event, ids);
        if (_closed || !mounted) return;
        setState(() {
          _lastActionSummary = report.errors.isNotEmpty
              ? report.errors.join(' · ')
              : report.completed.join(' · ');
        });
      }
    } catch (error) {
      if (mounted && !_closed) {
        setState(() => _error = '프레임 인식 오류: $error');
      }
    } finally {
      _processing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _camera?.stopImageStream();
    } else if (state == AppLifecycleState.resumed &&
        _camera?.value.isInitialized == true &&
        _camera?.value.isStreamingImages == false) {
      _camera?.startImageStream(_onFrame);
    }
  }

  @override
  void dispose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_closeResources());
    super.dispose();
  }

  Future<void> _closeResources() async {
    final camera = _camera;
    if (camera != null) {
      if (camera.value.isStreamingImages) await camera.stopImageStream();
      await camera.dispose();
    }
    await _pendingFrame;
    _detector?.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final camera = _camera;
    final ids = _visibleIds.toList()..sort();
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('마커 스캔'), backgroundColor: Colors.white),
      body: Stack(
        children: [
          Positioned.fill(
            child: camera?.value.isInitialized == true
                ? CameraPreview(camera!)
                : const Center(child: CircularProgressIndicator()),
          ),
          if (_error != null)
            Positioned.fill(
              child: ColoredBox(
                color: Colors.black87,
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 17),
                    ),
                  ),
                ),
              ),
            ),
          if (_error == null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: SafeArea(
                top: false,
                child: Container(
                  constraints: BoxConstraints(
                    maxHeight: MediaQuery.sizeOf(context).height * .55,
                  ),
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '실행 중 · 활성화된 자동화 ${widget.rules.where((rule) => rule.enabled).length}개',
                          style: const TextStyle(
                            color: AppPalette.blue,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          ids.isEmpty
                              ? '마커를 카메라에 보여 주세요'
                              : '인식된 마커  ${ids.join(', ')}',
                          style: const TextStyle(
                            color: AppPalette.ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _lastTriggeredRule == null
                              ? '충족된 규칙이 아직 없습니다'
                              : '최근 충족: $_lastTriggeredRule · 총 $_eventCount회',
                          style: const TextStyle(
                            color: AppPalette.muted,
                            fontSize: 14,
                          ),
                        ),
                        if (_lastActionSummary != null) ...[
                          const SizedBox(height: 6),
                          Text(
                            _lastActionSummary!,
                            style: const TextStyle(
                              color: AppPalette.muted,
                              fontSize: 13,
                            ),
                          ),
                        ],
                        MarkerInformationList(
                          observations: _observations,
                          frameWidth: _frameWidth,
                          frameHeight: _frameHeight,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
