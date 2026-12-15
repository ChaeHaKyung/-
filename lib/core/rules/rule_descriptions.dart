import 'automation_rule.dart';

String conditionKindLabel(ConditionKind kind) => switch (kind) {
  ConditionKind.markerVisible => '화면에 보임',
  ConditionKind.markerAppeared => '새로 나타남',
  ConditionKind.markerDisappeared => '화면에서 사라짐',
  ConditionKind.visibleFor => '계속 보임',
  ConditionKind.inZone => '지정 영역에 있음',
  ConditionKind.inDrawnRegion => '지정한 적치 구역에 있음',
  ConditionKind.movedBy => '처음 위치에서 이동',
  ConditionKind.rotatedBy => '처음 각도에서 회전',
  ConditionKind.markersNear => '다른 마커와 가까움',
};

String zoneLabel(MarkerZone zone) => switch (zone) {
  MarkerZone.top => '위쪽',
  MarkerZone.bottom => '아래쪽',
  MarkerZone.left => '왼쪽',
  MarkerZone.right => '오른쪽',
  MarkerZone.center => '가운데',
};

String describeCondition(RuleCondition condition) {
  final id = condition.markerId;
  return switch (condition.kind) {
    ConditionKind.markerVisible => '마커 $id가 보일 때',
    ConditionKind.markerAppeared => '마커 $id가 새로 나타날 때',
    ConditionKind.markerDisappeared =>
      '마커 $id가 ${condition.durationSeconds}초 이상 사라졌을 때',
    ConditionKind.visibleFor => '마커 $id가 ${condition.durationSeconds}초 이상 보일 때',
    ConditionKind.inZone => '마커 $id가 화면 ${zoneLabel(condition.zone)}에 있을 때',
    ConditionKind.inDrawnRegion =>
      '마커 $id가 ${condition.regionInput == RegionInput.phone ? '이 폰' : '다른 카메라'}의 적치 구역에 ${condition.durationSeconds}초 이상 있을 때',
    ConditionKind.movedBy =>
      '마커 $id가 처음 위치에서 화면 너비의 ${condition.threshold.toStringAsFixed(0)}% 이상 이동할 때',
    ConditionKind.rotatedBy =>
      '마커 $id가 처음 각도에서 ${condition.threshold.toStringAsFixed(0)}° 이상 회전할 때',
    ConditionKind.markersNear =>
      '마커 $id와 ${condition.otherMarkerId}가 화면 너비의 ${condition.threshold.toStringAsFixed(0)}% 이내로 가까울 때',
  };
}

String describeGroup(ConditionGroup group) {
  final joined = group.children
      .map(
        (node) => switch (node) {
          RuleCondition condition => describeCondition(condition),
          ConditionGroup nested => '(${describeGroup(nested)})',
        },
      )
      .join(group.join == ConditionJoin.all ? ' 그리고 ' : ' 또는 ');
  return joined;
}

String actionLabel(ActionKind kind) => switch (kind) {
  ActionKind.recordEvent => '이벤트 기록',
  ActionKind.notification => '알림 보내기',
  ActionKind.vibrate => '진동 울리기',
};

String describeAction(RuleAction action) => switch (action.kind) {
  ActionKind.recordEvent => '시간과 인식된 마커를 이 기기에 저장',
  ActionKind.notification =>
    '${action.title.isEmpty ? '규칙 이름' : action.title} · ${action.showBanner ? '배너' : '알림 센터'}${action.playSound ? ' · 소리' : ''}',
  ActionKind.vibrate => '조건이 충족되면 기기 진동',
};
