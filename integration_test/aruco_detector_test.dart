import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:integration_test/integration_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:physical_trigger/features/scanner/aruco_frame_detector.dart';
import 'package:physical_trigger/core/rules/rule_store.dart';
import 'package:physical_trigger/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('iPhone에서 새 규칙을 만들고 목록에 표시한다', (tester) async {
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: InMemoryRuleStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('새 규칙 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '마커 테스트');
    await tester.tap(find.text('규칙 저장'));
    await tester.pumpAndSettle();
    expect(find.text('마커 테스트'), findsOneWidget);
  });

  testWidgets('인쇄한 마커와 같은 사전의 ID 0을 기기에서 인식한다', (tester) async {
    final marker = cv.arucoGenerateImageMarker(
      cv.PredefinedDictionaryType.DICT_4X4_50,
      0,
      200,
      1,
    );
    final frame = Uint8List(240 * 240)..fillRange(0, 240 * 240, 255);
    try {
      final pixels = marker.data;
      for (var y = 0; y < 200; y++) {
        frame.setRange(
          (y + 20) * 240 + 20,
          (y + 20) * 240 + 220,
          pixels.skip(y * 200).take(200),
        );
      }
    } finally {
      marker.dispose();
    }

    final detector = ArucoFrameDetector();
    try {
      final observations = await detector.detectGray(
        frame,
        240,
        240,
        DateTime.now(),
      );
      expect(observations.map((item) => item.id), contains(0));
    } finally {
      detector.dispose();
    }
  });
}
