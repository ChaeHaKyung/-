import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'automation_rule.dart';

// 규칙 저장 방식을 UI에서 분리해 앱과 테스트가 같은 흐름을 사용하게 한다.
abstract class RuleStore {
  Future<List<AutomationRule>?> load();
  Future<void> save(List<AutomationRule> rules);
}

class PreferencesRuleStore implements RuleStore {
  PreferencesRuleStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'physical_trigger.rules.v1';
  final SharedPreferencesAsync _preferences;

  @override
  Future<List<AutomationRule>?> load() async {
    final raw = await _preferences.getString(_key);
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((item) {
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
    final raw = jsonEncode(
      rules
          .map(
            (rule) => {
              'id': rule.id,
              'name': rule.name,
              'markerIds': rule.conditions
                  .map((condition) => condition.markerId)
                  .toList(),
              'join': rule.join.name,
              'enabled': rule.enabled,
            },
          )
          .toList(),
    );
    await _preferences.setString(_key, raw);
  }
}

// 위젯 테스트에서 실제 기기 저장소 없이 규칙 흐름을 확인한다.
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
