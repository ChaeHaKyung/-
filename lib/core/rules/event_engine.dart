import 'dart:math';

import '../../models/marker_observation.dart';
import 'automation_rule.dart';

class AutomationEvent {
  const AutomationEvent({required this.rule, required this.occurredAt});

  final AutomationRule rule;
  final DateTime occurredAt;
}

// 관측값에서 조건 트리를 평가하고 false→true 전환에만 이벤트를 만든다.
class EventEngine {
  EventEngine(
    Iterable<AutomationRule> rules, {
    this.missingGracePeriod = const Duration(milliseconds: 350),
    this.inputSource = RegionInput.phone,
  }) : _rules = List.of(rules);

  final List<AutomationRule> _rules;
  final Duration missingGracePeriod;
  final RegionInput inputSource;
  final Map<String, bool> _previousMatches = {};
  final Map<int, DateTime> _firstSeenAt = {};
  final Map<int, DateTime> _lastSeenAt = {};
  final Map<int, Point<double>> _originCenter = {};
  final Map<int, double> _originAngle = {};
  final Map<int, MarkerObservation> _current = {};
  final Map<RuleCondition, DateTime> _regionEnteredAt = {};
  final Map<RuleCondition, DateTime> _regionLastSeenAt = {};
  final Set<int> _appeared = {};
  int _frameWidth = 1;
  int _frameHeight = 1;

  List<AutomationEvent> evaluate({
    Set<int>? visibleMarkerIds,
    List<MarkerObservation>? observations,
    required DateTime observedAt,
    int frameWidth = 1,
    int frameHeight = 1,
  }) {
    _frameWidth = max(1, frameWidth);
    _frameHeight = max(1, frameHeight);
    _current
      ..clear()
      ..addEntries((observations ?? []).map((item) => MapEntry(item.id, item)));
    final ids = visibleMarkerIds ?? _current.keys.toSet();
    _appeared.clear();
    for (final id in ids) {
      final previous = _lastSeenAt[id];
      if (previous == null ||
          observedAt.difference(previous) > missingGracePeriod) {
        _appeared.add(id);
        _firstSeenAt[id] = observedAt;
        final item = _current[id];
        if (item != null) {
          _originCenter[id] = item.center;
          _originAngle[id] = _angle(item);
        }
      }
      _lastSeenAt[id] = observedAt;
    }

    final events = <AutomationEvent>[];
    for (final rule in _rules) {
      if (!rule.enabled) {
        _previousMatches[rule.id] = false;
        continue;
      }
      final matches = _matchesNode(rule.conditionTree, observedAt);
      if (matches && !(_previousMatches[rule.id] ?? false)) {
        events.add(AutomationEvent(rule: rule, occurredAt: observedAt));
      }
      _previousMatches[rule.id] = matches;
    }
    return events;
  }

  bool _matchesNode(ConditionNode node, DateTime at) {
    if (node is RuleCondition) return _matches(node, at);
    final group = node as ConditionGroup;
    // 앞선 조건의 결과와 관계없이 모든 조건의 체류 시간을 매 프레임 갱신한다.
    final results = [
      for (final child in group.children) _matchesNode(child, at),
    ];
    return group.join == ConditionJoin.all
        ? results.every((value) => value)
        : results.any((value) => value);
  }

  bool _matches(RuleCondition condition, DateTime at) {
    final id = condition.markerId;
    final item = _current[id];
    return switch (condition.kind) {
      ConditionKind.markerVisible => _recentlyVisible(id, at),
      ConditionKind.markerAppeared => _appeared.contains(id),
      ConditionKind.markerDisappeared =>
        _lastSeenAt[id] != null &&
            !_recentlyVisible(id, at) &&
            at.difference(_lastSeenAt[id]!) >=
                Duration(seconds: condition.durationSeconds),
      ConditionKind.visibleFor =>
        _recentlyVisible(id, at) &&
            _firstSeenAt[id] != null &&
            at.difference(_firstSeenAt[id]!) >=
                Duration(seconds: condition.durationSeconds),
      ConditionKind.inZone => item != null && _inZone(item, condition.zone),
      ConditionKind.inDrawnRegion => _insideDrawnRegion(condition, item, at),
      ConditionKind.movedBy =>
        item != null &&
            _originCenter[id] != null &&
            (item.center - _originCenter[id]!).magnitude / _frameWidth * 100 >=
                condition.threshold,
      ConditionKind.rotatedBy =>
        item != null &&
            _originAngle[id] != null &&
            _angleDelta(_angle(item), _originAngle[id]!) >= condition.threshold,
      ConditionKind.markersNear =>
        item != null &&
            _current[condition.otherMarkerId] != null &&
            (item.center - _current[condition.otherMarkerId]!.center)
                        .magnitude /
                    _frameWidth *
                    100 <=
                condition.threshold,
    };
  }

  bool _recentlyVisible(int id, DateTime at) {
    final last = _lastSeenAt[id];
    if (last == null) return false;
    final elapsed = at.difference(last);
    return !elapsed.isNegative && elapsed <= missingGracePeriod;
  }

  // 프레임을 잠깐 놓쳐도 체류 시간을 유지하되, 구역 밖으로 나가면 즉시 초기화한다.
  bool _insideDrawnRegion(
    RuleCondition condition,
    MarkerObservation? item,
    DateTime at,
  ) {
    final region = condition.drawnRegion;
    if (region == null || condition.regionInput != inputSource) return false;
    if (item == null) {
      final last = _regionLastSeenAt[condition];
      if (last == null || at.difference(last) > missingGracePeriod) {
        _regionEnteredAt.remove(condition);
        _regionLastSeenAt.remove(condition);
        return false;
      }
    } else if (region.contains(
      item.center.x / _frameWidth,
      item.center.y / _frameHeight,
    )) {
      final last = _regionLastSeenAt[condition];
      if (last == null || at.difference(last) > missingGracePeriod) {
        _regionEnteredAt[condition] = at;
      }
      _regionLastSeenAt[condition] = at;
    } else {
      _regionEnteredAt.remove(condition);
      _regionLastSeenAt.remove(condition);
      return false;
    }
    final entered = _regionEnteredAt[condition];
    return entered != null &&
        at.difference(entered) >= Duration(seconds: condition.durationSeconds);
  }

  bool _inZone(MarkerObservation item, MarkerZone zone) {
    final x = item.center.x / _frameWidth;
    final y = item.center.y / _frameHeight;
    return switch (zone) {
      MarkerZone.top => y < 1 / 3,
      MarkerZone.bottom => y > 2 / 3,
      MarkerZone.left => x < 1 / 3,
      MarkerZone.right => x > 2 / 3,
      MarkerZone.center => x >= 1 / 3 && x <= 2 / 3 && y >= 1 / 3 && y <= 2 / 3,
    };
  }

  double _angle(MarkerObservation item) {
    final edge = item.corners[1] - item.corners[0];
    return atan2(edge.y, edge.x) * 180 / pi;
  }

  double _angleDelta(double a, double b) {
    final delta = (a - b).abs() % 360;
    return min(delta, 360 - delta);
  }
}
