import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:integration_test/integration_test.dart';
import 'package:opencv_dart/opencv_dart.dart' as cv;
import 'package:physical_trigger/features/scanner/aruco_frame_detector.dart';
import 'package:physical_trigger/features/markers/marker_png_generator.dart';
import 'package:physical_trigger/core/rules/rule_store.dart';
import 'package:physical_trigger/core/rules/automation_rule.dart';
import 'package:physical_trigger/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('iPhone에서 새 규칙을 만들고 목록에 표시한다', (tester) async {
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: InMemoryRuleStore()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('새 규칙 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '마커 테스트');
    await tester.tap(find.text('자동화 저장'));
    await tester.pumpAndSettle();
    expect(find.text('마커 테스트'), findsOneWidget);
  });

  testWidgets('자동화를 삭제하면 저장소에서도 사라진다', (tester) async {
    final store = InMemoryRuleStore();
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: store));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('자동화 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();
    expect(find.text('자동화 삭제'), findsOneWidget);
    await tester.tap(find.text('삭제').last);
    await tester.pumpAndSettle();
    expect(store.rules, isEmpty);
    expect(find.textContaining('아직 자동화가 없어요'), findsOneWidget);
  });

  testWidgets('하위 그룹만 해제하면 조건은 유지된다', (tester) async {
    final store = InMemoryRuleStore();
    await tester.pumpWidget(PhysicalTriggerApp(ruleStore: store));
    await tester.pumpAndSettle();
    expect(find.text('현재 스캔 대기 · 활성화 1개'), findsOneWidget);
    await tester.tap(find.text('새 규칙 만들기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '그룹 시험');
    await tester.tap(find.text('그룹 추가').first);
    await tester.pumpAndSettle();
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.ensureVisible(find.text('그룹 해제').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('그룹 해제').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('그룹 해제').last);
    await tester.pumpAndSettle();
    expect(find.text('하위 그룹'), findsNothing);
    await tester.tap(find.text('자동화 저장'));
    await tester.pumpAndSettle();
    expect(store.rules!.last.conditionTree.children.length, 2);
    expect(
      store.rules!.last.conditionTree.children.every(
        (node) => node is RuleCondition,
      ),
      isTrue,
    );
  });

  testWidgets('로컬 JPEG 카메라 주소에서 마커 ID 7을 읽는다', (tester) async {
    final jpeg = (await rootBundle.load(
      'integration_test/fixtures/network_marker_7.jpg',
    )).buffer.asUint8List();
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      request.response.headers.contentType = ContentType('image', 'jpeg');
      request.response.add(jpeg);
      await request.response.close();
    });
    try {
      await tester.pumpWidget(
        PhysicalTriggerApp(ruleStore: InMemoryRuleStore()),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('다른 카메라 연결'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'http://127.0.0.1:${server.port}/snapshot',
      );
      await tester.tap(find.text('연결하고 스캔'));
      for (var i = 0; i < 30 && find.text('인식된 마커 7').evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 200)),
        );
        await tester.pump();
      }
      expect(find.text('인식된 마커 7'), findsOneWidget);
    } finally {
      await tester.pumpWidget(const SizedBox.shrink());
      await server.close(force: true);
    }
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
  testWidgets('앱에서 만든 PNG가 같은 사전의 마커로 다시 인식된다', (tester) async {
    final png = await MarkerPngGenerator().generate(7);
    expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
    final codec = await ui.instantiateImageCodec(png);
    try {
      final frame = await codec.getNextFrame();
      try {
        final image = frame.image;
        expect(image.width, MarkerPngGenerator.outputPixels);
        expect(image.height, MarkerPngGenerator.outputPixels);
        final rgba = (await image.toByteData(
          format: ui.ImageByteFormat.rawRgba,
        ))!.buffer.asUint8List();
        final gray = Uint8List(image.width * image.height);
        for (var i = 0; i < gray.length; i++) {
          gray[i] = rgba[i * 4];
        }
        final detector = ArucoFrameDetector();
        try {
          final observations = await detector.detectGray(
            gray,
            image.width,
            image.height,
            DateTime.now(),
          );
          expect(observations.map((item) => item.id), contains(7));
        } finally {
          detector.dispose();
        }
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  });
}
