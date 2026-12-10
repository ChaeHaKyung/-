import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:physical_trigger/main.dart';
import 'package:physical_trigger/core/rules/rule_store.dart';

void main() {
  testWidgets('규칙을 만들고 조건 결합 방식을 고를 수 있다', (tester) async {
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: InMemoryRuleStore()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('새 규칙 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '공구 확인');
    await tester.tap(find.text('조건 추가'));
    await tester.pumpAndSettle();
    expect(find.text('마커 1'), findsOneWidget);

    tester.testTextInput.hide();
    await tester.ensureVisible(find.text('하나라도'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('하나라도'));
    await tester.tap(find.text('규칙 저장'));
    await tester.pumpAndSettle();

    expect(find.text('공구 확인'), findsOneWidget);
    expect(find.text('마커 0 또는 마커 1 · 화면에 보일 때'), findsOneWidget);
  });

  testWidgets('저장한 규칙이 앱을 다시 열어도 남는다', (tester) async {
    final store = InMemoryRuleStore();
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: store));
    await tester.pumpAndSettle();

    await tester.tap(find.text('새 규칙 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '저장 확인');
    await tester.tap(find.text('규칙 저장'));
    await tester.pumpAndSettle();
    expect(find.text('저장 확인'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: store));
    await tester.pumpAndSettle();
    expect(find.text('저장 확인'), findsOneWidget);
  });

  testWidgets('기존 규칙의 마커 ID를 수정할 수 있다', (tester) async {
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: InMemoryRuleStore()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('마커가 보이면 기록'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('마커 0'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '3');
    await tester.tap(find.text('적용'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('규칙 저장'));
    await tester.pumpAndSettle();

    expect(find.text('마커 3 · 화면에 보일 때'), findsOneWidget);
  });
}
