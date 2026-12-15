import 'dart:math';

import 'marker_observation.dart';

// 검출기가 반환한 네 꼭짓점에서 화면상 측정값만 계산한다.
// 실제 거리와 3D 자세는 카메라 보정 및 인쇄 마커의 실측 크기가 있어야 한다.
class MarkerMeasurement {
  MarkerMeasurement(this.observation, this.frameWidth, this.frameHeight)
    : assert(frameWidth > 0 && frameHeight > 0);

  final MarkerObservation observation;
  final int frameWidth;
  final int frameHeight;

  Point<double> get center => observation.center;
  double get centerXPercent => center.x / frameWidth * 100;
  double get centerYPercent => center.y / frameHeight * 100;

  // 네 변의 평균 길이는 원근에 따라 달라지는 화면상 크기다.
  double get apparentSidePixels {
    final points = observation.corners;
    var total = 0.0;
    for (var i = 0; i < 4; i++) {
      total += (points[(i + 1) % 4] - points[i]).magnitude;
    }
    return total / 4;
  }

  // 첫 번째 꼭짓점에서 두 번째 꼭짓점으로 향하는 변의 화면상 각도다.
  double get imageAngleDegrees {
    final edge = observation.corners[1] - observation.corners[0];
    return atan2(edge.y, edge.x) * 180 / pi;
  }

  double get areaPercent {
    final points = observation.corners;
    var twiceArea = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = points[i];
      final b = points[(i + 1) % 4];
      twiceArea += a.x * b.y - b.x * a.y;
    }
    return twiceArea.abs() / 2 / (frameWidth * frameHeight) * 100;
  }
}
