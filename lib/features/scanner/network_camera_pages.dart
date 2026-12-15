import 'dart:async';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../app_palette.dart';
import '../../core/actions/action_dispatcher.dart';
import '../../core/rules/automation_rule.dart';
import '../../core/rules/event_engine.dart';
import '../../models/marker_observation.dart';
import 'aruco_frame_detector.dart';
import 'marker_information_list.dart';
import 'network_camera_source.dart';

class NetworkCameraSetupPage extends StatefulWidget {
  const NetworkCameraSetupPage({super.key, required this.rules});
  final List<AutomationRule> rules;

  @override
  State<NetworkCameraSetupPage> createState() => _NetworkCameraSetupPageState();
}

class _NetworkCameraSetupPageState extends State<NetworkCameraSetupPage> {
  static const _urlKey = 'physical_trigger.network_camera_url.v1';
  final _preferences = SharedPreferencesAsync();
  final _url = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadUrl();
  }

  Future<void> _loadUrl() async {
    final saved = await _preferences.getString(_urlKey);
    if (mounted && saved != null) _url.text = saved;
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _connect() async {
    try {
      final uri = Uri.parse(_url.text.trim());
      // 주소와 운영체제별 허용 범위를 연결 전에 검사한다.
      NetworkCameraSource(uri).close();
      await _preferences.setString(_urlKey, uri.toString());
      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) =>
              NetworkScannerPage(uri: uri, rules: List.of(widget.rules)),
        ),
      );
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('다른 카메라 연결')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        children: [
          const Text(
            '카메라 영상 주소',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '다른 폰의 송출 앱이나 거치 카메라가 제공하는 MJPEG/JPEG 주소를 입력하세요.',
            style: TextStyle(color: AppPalette.muted, height: 1.5),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: _url,
            keyboardType: TextInputType.url,
            autocorrect: false,
            enableSuggestions: false,
            decoration: InputDecoration(
              labelText: 'MJPEG 또는 JPEG 주소',
              hintText: 'http://192.168.0.10:8080/video',
              helperText: 'iPhone: 로컬 HTTP/HTTPS · Android: HTTPS',
              filled: true,
              fillColor: AppPalette.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 18),
          FilledButton(onPressed: _connect, child: const Text('연결하고 스캔')),
          const SizedBox(height: 14),
          const Text(
            'RTSP 주소는 아직 지원하지 않습니다. 카메라 앱에서 MJPEG 또는 JPEG 주소를 확인해 주세요.',
            style: TextStyle(
              color: AppPalette.muted,
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    ),
  );
}

class NetworkScannerPage extends StatefulWidget {
  const NetworkScannerPage({super.key, required this.uri, required this.rules});
  final Uri uri;
  final List<AutomationRule> rules;

  @override
  State<NetworkScannerPage> createState() => _NetworkScannerPageState();
}

class _NetworkScannerPageState extends State<NetworkScannerPage>
    with WidgetsBindingObserver {
  late final ArucoFrameDetector _detector = ArucoFrameDetector();
  late EventEngine _engine = EventEngine(
    widget.rules,
    inputSource: RegionInput.network,
  );
  final AutomationActionRunner _actions = AutomationActionRunner();
  NetworkCameraSource? _source;
  Future<void>? _pendingFrame;
  Uint8List? _preview;
  String _status = '연결 중';
  String? _lastRule;
  String? _lastAction;
  Set<int> _ids = {};
  List<MarkerObservation> _observations = [];
  int _frameWidth = 0;
  int _frameHeight = 0;
  int _eventCount = 0;
  bool _processing = false;
  bool _closed = false;
  int _connectionGeneration = 0;
  DateTime? _lastProcessedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  void _start() {
    late final NetworkCameraSource source;
    source = NetworkCameraSource(
      widget.uri,
      onStatus: (value) {
        if (mounted && !_closed && _source == source && _status != value) {
          setState(() {
            _status = value;
            if (value != '연결됨') {
              // 연결이 끊긴 동안 이전 마커를 현재 관측으로 보여주지 않는다.
              _ids = {};
              _observations = [];
              _preview = null;
              _connectionGeneration++;
              _engine = EventEngine(
                widget.rules,
                inputSource: RegionInput.network,
              );
            }
          });
        }
      },
    );
    _source = source;
    unawaited(_consume(source));
  }

  Future<void> _consume(NetworkCameraSource source) async {
    await for (final jpeg in source.frames()) {
      if (_closed || !mounted || _source != source) break;
      final now = DateTime.now();
      if (_processing ||
          (_lastProcessedAt != null &&
              now.difference(_lastProcessedAt!) <
                  const Duration(milliseconds: 150))) {
        continue;
      }
      _lastProcessedAt = now;
      setState(() => _preview = jpeg);
      _processing = true;
      _pendingFrame = _process(jpeg, now, source, _connectionGeneration);
    }
  }

  Future<void> _process(
    Uint8List jpeg,
    DateTime at,
    NetworkCameraSource source,
    int generation,
  ) async {
    try {
      // JPEG를 회색조 프레임으로 펼쳐 내장 카메라와 같은 검출기로 전달한다.
      final codec = await ui.instantiateImageCodec(jpeg);
      late final Uint8List gray;
      late final int width;
      late final int height;
      try {
        final frame = await codec.getNextFrame();
        try {
          width = frame.image.width;
          height = frame.image.height;
          final rgba = (await frame.image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!.buffer.asUint8List();
          gray = Uint8List(width * height);
          for (var i = 0; i < gray.length; i++) {
            final offset = i * 4;
            gray[i] =
                ((rgba[offset] * 77 +
                    rgba[offset + 1] * 150 +
                    rgba[offset + 2] * 29) >>
                8);
          }
        } finally {
          frame.image.dispose();
        }
      } finally {
        codec.dispose();
      }
      final observations = await _detector.detectGray(gray, width, height, at);
      if (_closed ||
          !mounted ||
          _source != source ||
          _connectionGeneration != generation) {
        return;
      }
      final ids = observations.map((item) => item.id).toSet();
      final events = _engine.evaluate(
        observations: observations,
        observedAt: at,
        frameWidth: width,
        frameHeight: height,
      );
      setState(() {
        _ids = ids;
        _observations = observations;
        _frameWidth = width;
        _frameHeight = height;
        if (events.isNotEmpty) {
          _eventCount += events.length;
          _lastRule = events.last.rule.name;
        }
      });
      for (final event in events) {
        final report = await _actions.execute(event, ids);
        if (_closed ||
            !mounted ||
            _source != source ||
            _connectionGeneration != generation) {
          return;
        }
        setState(
          () => _lastAction = report.errors.isNotEmpty
              ? report.errors.join(' · ')
              : report.completed.join(' · '),
        );
      }
    } catch (error) {
      if (mounted &&
          !_closed &&
          _source == source &&
          _connectionGeneration == generation) {
        setState(() => _status = '영상 읽기 오류 · $error');
      }
    } finally {
      _processing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _source?.close();
      _source = null;
      if (mounted) {
        setState(() {
          _status = '일시 중지';
          _ids = {};
          _observations = [];
          _preview = null;
          _connectionGeneration++;
          _engine = EventEngine(widget.rules, inputSource: RegionInput.network);
        });
      }
    } else if (state == AppLifecycleState.resumed &&
        _source == null &&
        !_closed) {
      _start();
    }
  }

  @override
  void dispose() {
    _closed = true;
    WidgetsBinding.instance.removeObserver(this);
    _source?.close();
    unawaited(_closeDetector());
    super.dispose();
  }

  Future<void> _closeDetector() async {
    await _pendingFrame;
    _detector.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ids = _ids.toList()..sort();
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: const Text('다른 카메라 스캔')),
      body: Stack(
        children: [
          Positioned.fill(
            child: _preview == null
                ? Center(
                    child: Text(
                      _status,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white),
                    ),
                  )
                : Image.memory(
                    _preview!,
                    fit: BoxFit.contain,
                    gaplessPlayback: true,
                  ),
          ),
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
                        '$_status · 활성화된 자동화 ${widget.rules.where((rule) => rule.enabled).length}개',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppPalette.blue,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        ids.isEmpty ? '마커를 기다리는 중' : '인식된 마커 ${ids.join(', ')}',
                        style: const TextStyle(
                          color: AppPalette.ink,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _lastRule == null
                            ? '충족된 규칙이 아직 없습니다'
                            : '최근 충족: $_lastRule · 총 $_eventCount회',
                        style: const TextStyle(color: AppPalette.muted),
                      ),
                      if (_lastAction != null) ...[
                        const SizedBox(height: 6),
                        Text(
                          _lastAction!,
                          style: const TextStyle(color: AppPalette.muted),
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
