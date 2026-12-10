import 'automation_rule.dart';

class AutomationEvent {
  const AutomationEvent({required this.rule, required this.occurredAt});

  final AutomationRule rule;
  final DateTime occurredAt;
}

// 관측 프레임을 규칙과 비교해 상태가 false에서 true로 바뀔 때만 이벤트를 만듭니다.
// 같은 상태가 여러 프레임 유지돼도 작업이 매번 중복 실행되지 않습니다.
class EventEngine {
  EventEngine(
    Iterable<AutomationRule> rules, {
    this.missingGracePeriod = const Duration(milliseconds: 350),
  }) : _rules = List.of(rules);

  final List<AutomationRule> _rules;
  final Map<String, bool> _previousMatches = {};
  final Map<int, DateTime> _lastSeenAt = {};

  // 카메라가 잠깐 마커를 놓쳤을 때 규칙이 즉시 해제되지 않도록 하는 시간입니다.
  final Duration missingGracePeriod;

  List<AutomationEvent> evaluate({
    required Set<int> visibleMarkerIds,
    required DateTime observedAt,
  }) {
    final events = <AutomationEvent>[];
    for (final markerId in visibleMarkerIds) {
      _lastSeenAt[markerId] = observedAt;
    }

    for (final rule in _rules) {
      if (!rule.enabled) {
        _previousMatches[rule.id] = false;
        continue;
      }

      final matches = rule.join == ConditionJoin.all
          ? rule.conditions.every(
              (condition) => _matches(condition, observedAt),
            )
          : rule.conditions.any((condition) => _matches(condition, observedAt));

      if (matches && !(_previousMatches[rule.id] ?? false)) {
        events.add(AutomationEvent(rule: rule, occurredAt: observedAt));
      }
      _previousMatches[rule.id] = matches;
    }

    return events;
  }

  bool _matches(RuleCondition condition, DateTime observedAt) {
    return switch (condition.kind) {
      ConditionKind.markerVisible => _recentlyVisible(
        condition.markerId,
        observedAt,
      ),
    };
  }

  bool _recentlyVisible(int markerId, DateTime observedAt) {
    final lastSeenAt = _lastSeenAt[markerId];
    if (lastSeenAt == null) return false;
    final elapsed = observedAt.difference(lastSeenAt);
    return !elapsed.isNegative && elapsed <= missingGracePeriod;
  }
}
