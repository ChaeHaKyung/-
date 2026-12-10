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
  }) : _rules = List.of(rules);

  final List<AutomationRule> _rules;
  final Duration missingGracePeriod;
  final Map<String, bool> _previousMatches = {};
  final Map<int, DateTime> _firstSeenAt = {};
  final Map<int, DateTime> _lastSeenAt = {};
  final Map<int, Point<double>> _originCenter = {};
  final Map<int, double> _originAngle = {};
  final Map<int, MarkerObservation> _current = {};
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

  bool _matchesNode(ConditionNode node, DateTime at) => switch (node) {
    RuleCondition condition => _matches(condition, at),
    ConditionGroup group =>
      group.join == ConditionJoin.all
          ? group.children.every((item) => _matchesNode(item, at))
          : group.children.any((item) => _matchesNode(item, at)),
  };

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
