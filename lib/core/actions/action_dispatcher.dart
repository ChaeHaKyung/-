import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import '../rules/automation_rule.dart';
import '../rules/event_engine.dart';
import 'event_history_store.dart';

class ActionReport {
  const ActionReport({required this.completed, required this.errors});

  final List<String> completed;
  final List<String> errors;
}

// 조건이 충족되면 사용자가 배열한 동작을 위에서 아래로 실행한다.
class AutomationActionRunner {
  AutomationActionRunner({
    EventHistoryStore? history,
    FlutterLocalNotificationsPlugin? notifications,
  }) : _history = history ?? PreferencesEventHistoryStore(),
       _notifications = notifications ?? FlutterLocalNotificationsPlugin();

  final EventHistoryStore _history;
  final FlutterLocalNotificationsPlugin _notifications;
  bool _notificationsReady = false;
  bool? _notificationPermission;

  Future<ActionReport> execute(
    AutomationEvent event,
    Set<int> visibleIds,
  ) async {
    final completed = <String>[];
    final errors = <String>[];
    for (final action in event.rule.actions) {
      try {
        switch (action.kind) {
          case ActionKind.recordEvent:
            await _history.add(
              RecordedEvent(
                ruleId: event.rule.id,
                ruleName: event.rule.name,
                occurredAt: event.occurredAt,
                markerIds: visibleIds.toList()..sort(),
              ),
            );
            completed.add('이벤트 기록');
          case ActionKind.notification:
            await _notify(action, event);
            completed.add('알림 전송');
          case ActionKind.vibrate:
            await HapticFeedback.heavyImpact();
            completed.add('진동');
        }
      } catch (error) {
        errors.add('${_label(action.kind)} 실패: $error');
      }
    }
    return ActionReport(completed: completed, errors: errors);
  }

  String _label(ActionKind kind) => switch (kind) {
    ActionKind.recordEvent => '이벤트 기록',
    ActionKind.notification => '알림',
    ActionKind.vibrate => '진동',
  };

  Future<void> _notify(RuleAction action, AutomationEvent event) async {
    if (!_notificationsReady) {
      await _notifications.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_launcher'),
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      _notificationsReady = true;
    }
    _notificationPermission ??= await _requestPermission();
    if (_notificationPermission != true) {
      throw StateError('알림 권한이 꺼져 있습니다. 기기 설정에서 허용해 주세요.');
    }
    final loud = action.showBanner || action.playSound;
    await _notifications.show(
      id: event.occurredAt.millisecondsSinceEpoch.remainder(2147483647),
      title: action.title.isEmpty ? event.rule.name : action.title,
      body: action.body.isEmpty ? '자동화 조건이 충족됐습니다.' : action.body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          loud ? 'physical_trigger_alerts' : 'physical_trigger_quiet',
          loud ? '자동화 알림' : '조용한 자동화 알림',
          channelDescription: '마커 자동화 규칙이 실행되었을 때 표시합니다.',
          importance: loud ? Importance.high : Importance.low,
          priority: loud ? Priority.high : Priority.low,
          playSound: action.playSound,
        ),
        iOS: DarwinNotificationDetails(
          presentBanner: action.showBanner,
          presentList: true,
          presentSound: action.playSound,
        ),
      ),
    );
  }

  Future<bool> _requestPermission() async {
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return await _notifications
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return await _notifications
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    }
    return true;
  }
}
