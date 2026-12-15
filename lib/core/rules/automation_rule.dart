// 마커 관측값을 조합하는 규칙 트리와, 순서대로 실행할 동작을 정의한다.
enum ConditionJoin { all, any }

enum ConditionKind {
  markerVisible,
  markerAppeared,
  markerDisappeared,
  visibleFor,
  inZone,
  inDrawnRegion,
  movedBy,
  rotatedBy,
  markersNear,
}

enum MarkerZone { top, bottom, left, right, center }

enum RegionInput { phone, network }

// 영상 크기에 관계없이 같은 구역을 쓸 수 있도록 0~1 비율로 저장한다.
class DrawnRegion {
  const DrawnRegion({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
  }) : assert(left >= 0 && left < right && right <= 1),
       assert(top >= 0 && top < bottom && bottom <= 1);

  final double left;
  final double top;
  final double right;
  final double bottom;

  bool contains(double x, double y) =>
      x >= left && x <= right && y >= top && y <= bottom;
}

enum ActionKind { recordEvent, notification, vibrate }

sealed class ConditionNode {
  const ConditionNode();
}

class ConditionGroup extends ConditionNode {
  ConditionGroup({
    required List<ConditionNode> children,
    this.join = ConditionJoin.all,
  }) : children = List.unmodifiable(children) {
    if (children.isEmpty) throw ArgumentError('조건 그룹은 비어 있을 수 없습니다.');
  }

  final ConditionJoin join;
  final List<ConditionNode> children;

  ConditionGroup copyWith({
    ConditionJoin? join,
    List<ConditionNode>? children,
  }) => ConditionGroup(
    join: join ?? this.join,
    children: children ?? this.children,
  );
}

class RuleCondition extends ConditionNode {
  const RuleCondition({
    required this.kind,
    required this.markerId,
    this.otherMarkerId,
    this.threshold = 0,
    this.durationSeconds = 0,
    this.zone = MarkerZone.center,
    this.drawnRegion,
    this.regionInput = RegionInput.phone,
  });

  const RuleCondition.markerVisible(this.markerId)
    : kind = ConditionKind.markerVisible,
      otherMarkerId = null,
      threshold = 0,
      durationSeconds = 0,
      zone = MarkerZone.center,
      drawnRegion = null,
      regionInput = RegionInput.phone;

  final ConditionKind kind;
  final int markerId;
  final int? otherMarkerId;
  // 이동·거리: 화면 너비 %, 회전: 도. 실제 cm 거리는 보정 전에는 사용하지 않는다.
  final double threshold;
  final int durationSeconds;
  final MarkerZone zone;
  final DrawnRegion? drawnRegion;
  final RegionInput regionInput;
}

class RuleAction {
  const RuleAction.recordEvent()
    : kind = ActionKind.recordEvent,
      title = '',
      body = '',
      playSound = false,
      showBanner = false;

  const RuleAction.notification({
    required this.title,
    required this.body,
    this.playSound = true,
    this.showBanner = true,
  }) : kind = ActionKind.notification;

  const RuleAction.vibrate()
    : kind = ActionKind.vibrate,
      title = '',
      body = '',
      playSound = false,
      showBanner = false;

  final ActionKind kind;
  final String title;
  final String body;
  final bool playSound;
  final bool showBanner;
}

class AutomationRule {
  AutomationRule({
    required this.id,
    required this.name,
    ConditionGroup? conditionTree,
    List<RuleCondition>? conditions,
    required List<RuleAction> actions,
    ConditionJoin join = ConditionJoin.all,
    this.enabled = true,
  }) : conditionTree =
           conditionTree ??
           ConditionGroup(children: conditions ?? [], join: join),
       actions = List.unmodifiable(actions) {
    if (id.trim().isEmpty || name.trim().isEmpty) {
      throw ArgumentError('규칙 ID와 이름은 비어 있을 수 없습니다.');
    }
    if (actions.isEmpty) throw ArgumentError('실행 동작이 하나 이상 필요합니다.');
  }

  final String id;
  final String name;
  final ConditionGroup conditionTree;
  final List<RuleAction> actions;
  final bool enabled;

  // 기존 규칙 화면과 저장 데이터에서 마커 ID 목록을 참조할 수 있게 한다.
  List<RuleCondition> get conditions => _flatten(conditionTree).toList();
  ConditionJoin get join => conditionTree.join;

  Iterable<RuleCondition> _flatten(ConditionNode node) sync* {
    switch (node) {
      case RuleCondition condition:
        yield condition;
      case ConditionGroup group:
        for (final child in group.children) {
          yield* _flatten(child);
        }
    }
  }
}
