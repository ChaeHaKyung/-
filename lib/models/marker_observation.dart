import 'dart:math';

// 카메라가 한 순간에 인식한 ArUco 마커 하나의 정보를 담습니다.
class MarkerObservation {
  MarkerObservation({
    required this.id,
    required List<Point<double>> corners,
    required this.observedAt,
  }) : corners = List.unmodifiable(corners) {
    // ArUco 마커는 사각형이므로 꼭짓점 좌표가 정확히 4개여야 합니다.
    if (corners.length != 4) {
      throw ArgumentError.value(corners, 'corners', '꼭짓점은 4개여야 합니다.');
    }
  }

  // 마커에 인쇄된 고유 번호입니다.
  final int id;

  // 카메라 영상에서 찾은 네 꼭짓점의 픽셀 좌표입니다.
  // 외부 코드가 좌표 목록을 수정하지 못하도록 복사해 보관합니다.
  final List<Point<double>> corners;

  // 이 마커를 관측한 시각입니다. 이후 움직임과 지속 시간을 계산할 때 사용합니다.
  final DateTime observedAt;

  // 네 꼭짓점의 평균을 구해 화면 속 마커 중심 좌표를 계산합니다.
  Point<double> get center {
    final x = corners.map((point) => point.x).reduce((a, b) => a + b) / 4;
    final y = corners.map((point) => point.y).reduce((a, b) => a + b) / 4;

    return Point(x, y);
  }
}
