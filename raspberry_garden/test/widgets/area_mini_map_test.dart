import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/area_map.dart';
import 'package:raspberry_garden/widgets/area_mini_map.dart';

void main() {
  final status = AreaMapStatus.fromJson({
    'groups': [
      {'name': 'アルゼーペン', 'country': 'マーゼランド王国', 'x': 0.3, 'y': 0.4},
      {'name': 'サブロスク', 'country': 'マーゼランド王国', 'x': 0.6, 'y': 0.5},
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
