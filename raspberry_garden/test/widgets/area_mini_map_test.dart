import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/area_map.dart';
import 'package:raspberry_garden/widgets/area_mini_map.dart';

void main() {
  final status = AreaMapStatus.fromJson({
    'groups': [
      {'name': 'アルゼーペン', 'country': 'マーゼランド王国', 'x': 0.3, 'y': 0.4},
      // はじめは今いるところを真ん中に10倍で出すので、近くの行き先にする
      {'name': 'サブロスク', 'country': 'マーゼランド王国', 'x': 0.32, 'y': 0.41},
      {'name': '未配置の町', 'country': 'その他'},
    ],
    'myGroup': 'アルゼーペン',
    'areaGroups': {'サブロスク': 'サブロスク', 'アルゼーペン近郊': 'アルゼーペン', '遠い町': '未配置の町'},
  });

  testWidgets('今いるところと行き先のピンを出し、行き先のピンを押すとそのエリアを渡す', (tester) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: AreaMiniMap(
              status: status,
              areas: const ['サブロスク', '遠い町'],
              onTapArea: tapped.add,
            ),
          ),
        ),
      ),
    );
    expect(find.text('現在地'), findsOneWidget);
    expect(find.text('サブロスク'), findsOneWidget);
    // ピンの位置が決まっていない行き先は出さない
    expect(find.text('遠い町'), findsNothing);
    await tester.tap(find.text('サブロスク'));
    expect(tapped, ['サブロスク']);
  });

  testWidgets('はじめは10倍に拡大して今いるところを真ん中に出し、ピンは拡大しても同じ大きさ', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            child: AreaMiniMap(status: status, areas: const ['サブロスク']),
          ),
        ),
      ),
    );
    final viewer = tester.widget<InteractiveViewer>(find.byType(InteractiveViewer));
    expect(viewer.transformationController!.value.getMaxScaleOnAxis(), AreaMiniMap.initialScale);
    expect(AreaMiniMap.initialScale, 10);
    // 今いるところのピンは、地図の真ん中あたり（横）に出る
    final map = tester.getRect(find.byType(InteractiveViewer));
    final here = tester.getRect(find.byIcon(Icons.location_on_rounded).first);
    expect((here.center.dx - map.center.dx).abs(), lessThan(20));
    // ピンは拡大しても、もとの大きさ（18）のまま
    expect(here.width, closeTo(18, 0.5));
  });

  test('ピンが一つも置けないときは hasPins が false', () {
    final none = AreaMapStatus.fromJson({
      'groups': [
        {'name': '未配置の町'},
      ],
      'areaGroups': {'遠い町': '未配置の町'},
    });
    expect(AreaMiniMap(status: none, areas: const ['遠い町']).hasPins, isFalse);
    expect(AreaMiniMap(status: status, areas: const ['サブロスク']).hasPins, isTrue);
  });
}
