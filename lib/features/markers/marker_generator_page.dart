import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../app_palette.dart';
import 'marker_png_generator.dart';

class MarkerGeneratorPage extends StatefulWidget {
  const MarkerGeneratorPage({super.key});

  @override
  State<MarkerGeneratorPage> createState() => _MarkerGeneratorPageState();
}

class _MarkerGeneratorPageState extends State<MarkerGeneratorPage> {
  final _idController = TextEditingController(text: '0');
  final _generator = MarkerPngGenerator();
  Uint8List? _png;
  int? _generatedId;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _idController.dispose();
    super.dispose();
  }

  Future<void> _generate() async {
    final id = int.tryParse(_idController.text.trim());
    if (id == null || id < 0 || id > 49) {
      setState(() => _error = '마커 ID는 0부터 49까지 선택해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _png = null;
    });
    try {
      final png = await _generator.generate(id);
      if (!mounted) return;
      setState(() {
        _png = png;
        _generatedId = id;
      });
    } catch (error) {
      if (mounted) setState(() => _error = '마커를 만들 수 없습니다. $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePng() async {
    final png = _png;
    final id = _generatedId;
    if (png == null || id == null) return;
    try {
      final box = context.findRenderObject() as RenderBox?;
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile.fromData(png, mimeType: 'image/png')],
          fileNameOverrides: ['aruco_4x4_50_id_$id.png'],
          sharePositionOrigin: box == null
              ? null
              : box.localToGlobal(Offset.zero) & box.size,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('PNG를 공유할 수 없습니다. $error')));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('마커 만들기')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 32),
        children: [
          const Text(
            '종이에 붙일 마커',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.w800,
              color: AppPalette.ink,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '자동화에서 사용할 ID를 골라 PNG로 저장하세요.',
            style: TextStyle(color: AppPalette.muted),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: _idController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: '마커 ID',
              helperText: '0~49 · 스캐너와 같은 4×4 사전',
              filled: true,
              fillColor: AppPalette.surface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: _busy ? null : _generate,
            child: Text(_busy ? '만드는 중…' : '마커 생성'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
          if (_png != null) ...[
            const SizedBox(height: 28),
            Center(
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: AppPalette.border),
                ),
                child: Image.memory(
                  _png!,
                  width: 260,
                  height: 260,
                  filterQuality: FilterQuality.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Center(
              child: Text(
                'ID $_generatedId',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: _sharePng,
              icon: const Icon(Icons.ios_share_rounded),
              label: const Text('PNG 저장·공유'),
            ),
            const SizedBox(height: 12),
            const Text(
              '인쇄할 때 정사각형 비율을 유지하고 검은 테두리 주변의 흰 여백을 남겨 주세요.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppPalette.muted, fontSize: 13),
            ),
          ],
        ],
      ),
    ),
  );
}
