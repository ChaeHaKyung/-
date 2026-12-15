import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'automation_rule.dart';

abstract class RuleStore {
  Future<List<AutomationRule>?> load();
  Future<void> save(List<AutomationRule> rules);
}

class PreferencesRuleStore implements RuleStore {
  PreferencesRuleStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'physical_trigger.rules.v2';
  static const _legacyKey = 'physical_trigger.rules.v1';
  final SharedPreferencesAsync _preferences;

  @override
  Future<List<AutomationRule>?> load() async {
    final current = await _preferences.getString(_key);
    if (current != null) {
      return (jsonDecode(current) as List<dynamic>)
          .map((item) => _ruleFromJson(item as Map<String, dynamic>))
          .toList();
    }
    // 기존 사용자 규칙을 지우지 않고 단일 그룹 트리로 읽는다.
    final legacy = await _preferences.getString(_legacyKey);
    if (legacy == null) return null;
    return (jsonDecode(legacy) as List<dynamic>).map((item) {
      final map = item as Map<String, dynamic>;
      return AutomationRule(
        id: map['id'] as String,
        name: map['name'] as String,
        conditions: (map['markerIds'] as List<dynamic>)
            .map((id) => RuleCondition.markerVisible(id as int))
            .toList(),
        actions: [const RuleAction.recordEvent()],
        join: ConditionJoin.values.byName(map['join'] as String),
        enabled: map['enabled'] as bool,
      );
    }).toList();
  }

  @override
  Future<void> save(List<AutomationRule> rules) async {
    await _preferences.setString(
      _key,
      jsonEncode(rules.map(_ruleToJson).toList()),
    );
  }

  Map<String, dynamic> _ruleToJson(AutomationRule rule) => {
    'id': rule.id,
    'name': rule.name,
    'enabled': rule.enabled,
    'conditionTree': _nodeToJson(rule.conditionTree),
    'actions': rule.actions.map(_actionToJson).toList(),
  };

  AutomationRule _ruleFromJson(Map<String, dynamic> map) => AutomationRule(
    id: map['id'] as String,
    name: map['name'] as String,
    enabled: map['enabled'] as bool? ?? true,
    conditionTree: _nodeFromJson(
      map['conditionTree'] as Map<String, dynamic>,
    ) as ConditionGroup,
    actions: (map['actions'] as List<dynamic>)
        .map((item) => _actionFromJson(item as Map<String, dynamic>))
        .toList(),
  );

  Map<String, dynamic> _nodeToJson(ConditionNode node) => switch (node) {
    ConditionGroup group => {
      'type': 'group',
      'join': group.join.name,
      'children': group.children.map(_nodeToJson).toList(),
    },
    RuleCondition condition => {
      'type': 'condition',
      'kind': condition.kind.name,
      'markerId': condition.markerId,
      'otherMarkerId': condition.otherMarkerId,
      'threshold': condition.threshold,
      'durationSeconds': condition.durationSeconds,
      'zone': condition.zone.name,
      'regionInput': condition.regionInput.name,
      if (condition.drawnRegion case final region?)
        'drawnRegion': {
          'left': region.left,
          'top': region.top,
          'right': region.right,
          'bottom': region.bottom,
        },
    },
  };

  ConditionNode _nodeFromJson(Map<String, dynamic> map) {
    if (map['type'] == 'group') {
      return ConditionGroup(
        join: ConditionJoin.values.byName(map['join'] as String),
        children: (map['children'] as List<dynamic>)
            .map((item) => _nodeFromJson(item as Map<String, dynamic>))
            .toList(),
      );
    }
    return RuleCondition(
      kind: ConditionKind.values.byName(map['kind'] as String),
      markerId: map['markerId'] as int,
      otherMarkerId: map['otherMarkerId'] as int?,
      threshold: (map['threshold'] as num? ?? 0).toDouble(),
      durationSeconds: map['durationSeconds'] as int? ?? 0,
      zone: MarkerZone.values.byName(map['zone'] as String? ?? 'center'),
      regionInput: RegionInput.values.byName(
        map['regionInput'] as String? ?? 'phone',
      ),
      drawnRegion: switch (map['drawnRegion']) {
        final Map<String, dynamic> region => DrawnRegion(
          left: (region['left'] as num).toDouble(),
          top: (region['top'] as num).toDouble(),
          right: (region['right'] as num).toDouble(),
          bottom: (region['bottom'] as num).toDouble(),
        ),
        _ => null,
      },
    );
  }

  Map<String, dynamic> _actionToJson(RuleAction action) => {
    'kind': action.kind.name,
    'title': action.title,
    'body': action.body,
    'playSound': action.playSound,
    'showBanner': action.showBanner,
  };

  RuleAction _actionFromJson(Map<String, dynamic> map) {
    return switch (ActionKind.values.byName(map['kind'] as String)) {
      ActionKind.recordEvent => const RuleAction.recordEvent(),
      ActionKind.notification => RuleAction.notification(
        title: map['title'] as String? ?? '',
        body: map['body'] as String? ?? '',
        playSound: map['playSound'] as bool? ?? true,
        showBanner: map['showBanner'] as bool? ?? true,
      ),
      ActionKind.vibrate => const RuleAction.vibrate(),
    };
  }
}

class InMemoryRuleStore implements RuleStore {
  List<AutomationRule>? rules;

  @override
  Future<List<AutomationRule>?> load() async =>
      rules == null ? null : List.of(rules!);

  @override
  Future<void> save(List<AutomationRule> value) async {
    rules = List.of(value);
  }
}
