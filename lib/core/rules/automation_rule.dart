// 사용자가 앱에서 조합할 수 있는 자동화 규칙의 최소 단위입니다.
// 카메라 인식 코드와 UI가 이 모델에 의존하고, 서로 직접 연결되지 않게 합니다.

enum ConditionJoin { all, any }

enum ConditionKind { markerVisible }

enum ActionKind { recordEvent }

class RuleCondition {
  const RuleCondition.markerVisible(this.markerId)
    : kind = ConditionKind.markerVisible;

  final ConditionKind kind;
  final int markerId;
}

class RuleAction {
  const RuleAction.recordEvent() : kind = ActionKind.recordEvent;

  final ActionKind kind;
}

class AutomationRule {
  AutomationRule({
    required this.id,
    required this.name,
    required List<RuleCondition> conditions,
    required List<RuleAction> actions,
    this.join = ConditionJoin.all,
    this.enabled = true,
  }) : conditions = List.unmodifiable(conditions),
       actions = List.unmodifiable(actions) {
    if (id.trim().isEmpty || name.trim().isEmpty) {
      throw ArgumentError('규칙 ID와 이름은 비어 있을 수 없습니다.');
    }
    if (conditions.isEmpty || actions.isEmpty) {
      throw ArgumentError('규칙에는 조건과 실행 동작이 각각 하나 이상 필요합니다.');
    }
  }

  final String id;
  final String name;
  final List<RuleCondition> conditions;
  final List<RuleAction> actions;
  final ConditionJoin join;
  final bool enabled;
}
