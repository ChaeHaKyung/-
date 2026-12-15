import 'package:material_ui/material_ui.dart';

import '../../app_palette.dart';
import '../../models/marker_measurement.dart';
import '../../models/marker_observation.dart';

class MarkerInformationList extends StatelessWidget {
  const MarkerInformationList({
    super.key,
    required this.observations,
    required this.frameWidth,
    required this.frameHeight,
  });

  final List<MarkerObservation> observations;
  final int frameWidth;
  final int frameHeight;

  @override
  Widget build(BuildContext context) {
    if (observations.isEmpty || frameWidth <= 0 || frameHeight <= 0) {
      return const SizedBox.shrink();
    }
    final sorted = List<MarkerObservation>.of(observations)
      ..sort((a, b) => a.id.compareTo(b.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        const Divider(height: 1),
        for (final observation in sorted)
          _MarkerRow(
            measurement: MarkerMeasurement(
              observation,
              frameWidth,
              frameHeight,
            ),
          ),
        const SizedBox(height: 4),
        const Text(
          '좌표·각도·크기는 영상 기준입니다. 실제 거리와 3D 자세는 카메라 보정 후 제공됩니다.',
          style: TextStyle(color: AppPalette.muted, fontSize: 11),
        ),
      ],
    );
  }
}

class _MarkerRow extends StatelessWidget {
  const _MarkerRow({required this.measurement});

  final MarkerMeasurement measurement;

  @override
  Widget build(BuildContext context) {
    final m = measurement;
    final center = m.center;
    final corners = m.observation.corners;
    return ExpansionTile(
      key: ValueKey('marker-${m.observation.id}'),
      tilePadding: EdgeInsets.zero,
      childrenPadding: const EdgeInsets.only(bottom: 8),
      title: Text(
        'ID ${m.observation.id}  ·  중심 (${center.x.toStringAsFixed(0)}, ${center.y.toStringAsFixed(0)}) px',
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        '화면 ${m.centerXPercent.toStringAsFixed(1)}%, ${m.centerYPercent.toStringAsFixed(1)}%  ·  각도 ${m.imageAngleDegrees.toStringAsFixed(1)}°',
        style: const TextStyle(fontSize: 12),
      ),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            '네 변 평균 ${m.apparentSidePixels.toStringAsFixed(1)} px  ·  화면 면적 ${m.areaPercent.toStringAsFixed(2)}%',
            style: const TextStyle(fontSize: 12, color: AppPalette.muted),
          ),
        ),
        const SizedBox(height: 4),
        for (var i = 0; i < corners.length; i++)
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${['좌상', '우상', '우하', '좌하'][i]}  (${corners[i].x.toStringAsFixed(0)}, ${corners[i].y.toStringAsFixed(0)}) px',
              style: const TextStyle(fontSize: 12, color: AppPalette.muted),
            ),
          ),
      ],
    );
  }
}
