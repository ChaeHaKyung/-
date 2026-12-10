import 'package:flutter_test/flutter_test.dart';
import 'package:physical_trigger/core/rules/automation_rule.dart';
import 'package:physical_trigger/core/rules/event_engine.dart';

void main() {
  test('연속 프레임에서 같은 규칙을 중복 실행하지 않는다', () {
    final rule = AutomationRule(
      id: 'both-visible',
      name: '두 마커가 모두 보이면 기록',
      conditions: [
        const RuleCondition.markerVisible(0),
        const RuleCondition.markerVisible(1),
      ],
      actions: [const RuleAction.recordEvent()],
    );
    final engine = EventEngine([rule]);
    final now = DateTime.utc(2026, 12, 9);

    expect(engine.evaluate(visibleMarkerIds: {0}, observedAt: now), isEmpty);
    expect(
      engine.evaluate(visibleMarkerIds: {0, 1}, observedAt: now),
      hasLength(1),
    );
    expect(engine.evaluate(visibleMarkerIds: {0, 1}, observedAt: now), isEmpty);
    // 한 프레임 놓친 뒤 바로 다시 보이면 새 이벤트로 취급하지 않습니다.
    expect(
      engine.evaluate(
        visibleMarkerIds: {1},
        observedAt: now.add(const Duration(milliseconds: 100)),
      ),
      isEmpty,
    );
    expect(
      engine.evaluate(
        visibleMarkerIds: {0, 1},
        observedAt: now.add(const Duration(milliseconds: 200)),
      ),
      isEmpty,
    );
    // 충분히 오래 보이지 않은 뒤 다시 등장하면 새 이벤트를 만듭니다.
    expect(
      engine.evaluate(
        visibleMarkerIds: {1},
        observedAt: now.add(const Duration(milliseconds: 600)),
      ),
      isEmpty,
    );
    expect(
      engine.evaluate(
        visibleMarkerIds: {0, 1},
        observedAt: now.add(const Duration(milliseconds: 700)),
      ),
      hasLength(1),
    );
  });

  test('OR 조건에서는 하나의 마커만 보여도 실행한다', () {
    final rule = AutomationRule(
      id: 'either-visible',
      name: '둘 중 하나가 보이면 기록',
      join: ConditionJoin.any,
      conditions: [
        const RuleCondition.markerVisible(0),
        const RuleCondition.markerVisible(1),
      ],
      actions: [const RuleAction.recordEvent()],
    );
    final engine = EventEngine([rule]);

    expect(
      engine.evaluate(visibleMarkerIds: {1}, observedAt: DateTime.now()),
      hasLength(1),
    );
  });
}
