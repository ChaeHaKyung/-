import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:physical_trigger/core/rules/automation_rule.dart';
import 'package:physical_trigger/core/rules/rule_store.dart';
import 'package:physical_trigger/main.dart';

void main() {
  testWidgets('하위 그룹을 만들고 저장한 뒤 토글해도 구조가 남는다', (tester) async {
    final store = InMemoryRuleStore();
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: store));
    await tester.pumpAndSettle();

    await tester.tap(find.text('새 규칙 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '공구 확인');
    await tester.tap(find.text('그룹 추가').first);
    await tester.pumpAndSettle();
    expect(find.text('하위 그룹'), findsOneWidget);

    await tester.ensureVisible(find.text('자동화 저장'));
    await tester.tap(find.text('자동화 저장'));
    await tester.pumpAndSettle();
    expect(
      store.rules!.single.conditionTree.children.last,
      isA<ConditionGroup>(),
    );

    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(
      store.rules!.single.conditionTree.children.last,
      isA<ConditionGroup>(),
    );
  });

  testWidgets('조건 종류와 실행 동작을 편집해 저장한다', (tester) async {
    final store = InMemoryRuleStore();
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: store));
    await tester.pumpAndSettle();
    await tester.tap(find.text('마커가 보이면 기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('마커 0가 보일 때'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('화면에 보임').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('계속 보임').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '3');
    await tester.tap(find.text('적용'));
    await tester.pumpAndSettle();
    expect(find.text('마커 0가 3초 이상 보일 때'), findsOneWidget);

    await tester.ensureVisible(find.text('실행 추가'));
    await tester.tap(find.text('실행 추가'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('알림 보내기').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '공구 확인 알림');
    await tester.tap(find.text('적용'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('자동화 저장'));
    await tester.tap(find.text('자동화 저장'));
    await tester.pumpAndSettle();

    final rule = store.rules!.single;
    expect(rule.conditions.single.kind, ConditionKind.visibleFor);
    expect(rule.conditions.single.durationSeconds, 3);
    expect(rule.actions.last.kind, ActionKind.notification);
  });
}
