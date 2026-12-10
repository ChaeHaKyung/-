import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class RecordedEvent {
  const RecordedEvent({
    required this.ruleId,
    required this.ruleName,
    required this.occurredAt,
    required this.markerIds,
  });

  final String ruleId;
  final String ruleName;
  final DateTime occurredAt;
  final List<int> markerIds;

  Map<String, dynamic> toJson() => {
    'ruleId': ruleId,
    'ruleName': ruleName,
    'occurredAt': occurredAt.toIso8601String(),
    'markerIds': markerIds,
  };

  factory RecordedEvent.fromJson(Map<String, dynamic> map) => RecordedEvent(
    ruleId: map['ruleId'] as String,
    ruleName: map['ruleName'] as String,
    occurredAt: DateTime.parse(map['occurredAt'] as String),
    markerIds: (map['markerIds'] as List<dynamic>).cast<int>(),
  );
}

abstract class EventHistoryStore {
  Future<List<RecordedEvent>> load();
  Future<void> add(RecordedEvent event);
}

class PreferencesEventHistoryStore implements EventHistoryStore {
  PreferencesEventHistoryStore({SharedPreferencesAsync? preferences})
    : _preferences = preferences ?? SharedPreferencesAsync();

  static const _key = 'physical_trigger.history.v1';
  final SharedPreferencesAsync _preferences;

  @override
  Future<List<RecordedEvent>> load() async {
    final raw = await _preferences.getString(_key);
    if (raw == null) return [];
    return (jsonDecode(raw) as List<dynamic>)
        .map((item) => RecordedEvent.fromJson(item as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> add(RecordedEvent event) async {
    final events = await load();
    events.insert(0, event);
    // 기기에 기록이 끝없이 쌓이지 않도록 최근 200개만 보관한다.
    await _preferences.setString(
      _key,
      jsonEncode(events.take(200).map((item) => item.toJson()).toList()),
    );
  }
}

class InMemoryEventHistoryStore implements EventHistoryStore {
  final List<RecordedEvent> events = [];

  @override
  Future<List<RecordedEvent>> load() async => List.of(events);

  @override
  Future<void> add(RecordedEvent event) async => events.insert(0, event);
}
