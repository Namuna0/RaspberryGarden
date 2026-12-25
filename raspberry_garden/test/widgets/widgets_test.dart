import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/side_menu.dart';
import 'package:raspberry_garden/widgets/battle/battle_unit.dart';
import 'package:raspberry_garden/widgets/character/character_text_view.dart';
import 'package:raspberry_garden/widgets/data/data_text_view.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: SingleChildScrollView(child: child)),
);

void main() {
  testWidgets('データの文章：見出しの名前と、【項目】の値を表示する', (tester) async {
    await tester.pumpWidget(
      _host(const DataTextView(text: '《マナアロー》\n【消費リソース】ACT-6, MP-6')),
    );

    expect(find.textContaining('マナアロー'), findsOneWidget);
    expect(find.textContaining('ACT-6, MP-6'), findsOneWidget);
  });

  testWidgets('キャラクターの文章：●見出しと、《項目》の名前を表示する', (tester) async {
    await tester.pumpWidget(
      _host(const CharacterTextView(text: '●技能\n《マナアロー》 100')),
    );

    expect(find.text('技能'), findsOneWidget);
    expect(find.text('マナアロー'), findsOneWidget);
    expect(find.text('100'), findsOneWidget);
  });

  testWidgets('戦場の1体：HP・SP・SAN・MP の現在値と最大値をすべてゲージに出す', (tester) async {
    const actor = BattleActor(
      id: 'p1',
      name: 'ミルフィ',
      team: '味方',
      isNpc: false,
      mine: true,
      state: '行動前',
      act: 4,
      resources: [
        BattleResource(name: 'HP', value: 22, max: 30),
        BattleResource(name: 'SP', value: 8, max: 10),
        BattleResource(name: 'SAN', value: 12, max: 20),
        BattleResource(name: 'MP', value: 12, max: 20),
      ],
      buffs: [],
    );

    await tester.pumpWidget(_host(const BattleUnit(actor: actor)));

    expect(find.text('ミルフィ'), findsOneWidget);
    expect(find.text('HP 22/30'), findsOneWidget);
    expect(find.text('SP 8/10'), findsOneWidget);
    expect(find.text('SAN 12/20'), findsOneWidget);
    expect(find.text('MP 12/20'), findsOneWidget);
  });

  testWidgets('戦場の1体：ACT はアイコンのすぐ下（名前より上）に出し、資源の文字はバーの中に入れる', (tester) async {
    const actor = BattleActor(
      id: 'p1',
      name: 'ミルフィ',
      team: '味方',
      isNpc: false,
      mine: true,
      state: '行動前',
      act: 4,
      resources: [
        BattleResource(name: 'HP', value: 22, max: 30),
        BattleResource(name: 'SAN', value: 12, max: 20),
      ],
      buffs: [],
    );
    await tester.pumpWidget(_host(const BattleUnit(actor: actor)));

    final icon = tester.getRect(find.text('ミ'));
    final act = tester.getRect(find.text('ACT 4'));
    final name = tester.getRect(find.text('ミルフィ'));
    expect(act.top, greaterThan(icon.bottom));
    expect(act.bottom, lessThanOrEqualTo(name.top));
    expect((act.center.dx - icon.center.dx).abs(), lessThan(1));

    // 文字はバー（角の丸い枠）の中に収まる。
    final text = tester.getRect(find.text('HP 22/30'));
    final bar = tester.getRect(
      find
          .ancestor(of: find.text('HP 22/30'), matching: find.byType(ClipRRect))
          .first,
    );
    expect(bar.contains(text.topLeft), isTrue);
    expect(bar.contains(text.bottomRight - const Offset(0.01, 0.01)), isTrue);
  });

  testWidgets('1体は指定の幅に収まり、狭い画面でも資源の文字で例外が出ない', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const actor = BattleActor(
      id: 'p1',
      name: 'ミルフィ',
      team: '味方',
      isNpc: false,
      mine: true,
      state: '行動前',
      act: 4,
      resources: [
        BattleResource(name: 'HP', value: 22, max: 30),
        BattleResource(name: 'SP', value: 8, max: 10),
        BattleResource(name: 'SAN', value: 12, max: 20),
        BattleResource(name: 'MP', value: 12, max: 20),
      ],
      buffs: [],
    );
    await tester.pumpWidget(_host(const BattleUnit(actor: actor, width: 92)));

    expect(tester.takeException(), isNull);
    expect(find.text('SAN 12/20'), findsOneWidget);
  });

  testWidgets('メニュー：全部の画面の名前が並び、選ぶと onSelect が呼ばれる', (tester) async {
    AppSection? picked;
    late final AnimationController menu;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            menu = AnimationController(vsync: tester, value: 1);
            return Scaffold(
              body: SideMenu(
                animation: menu,
                selected: AppSection.chat,
                onSelect: (s) => picked = s,
                onClose: () {},
              ),
            );
          },
        ),
      ),
    );
    await tester.pump();

    // キャラクター記録の仲間（所有品・装備・記録）はメニューに出さず、キャラクター記録の画面の中で選ぶ。
    for (final hidden in ['所有品', '装備', '農地記録', 'ハウジング記録', 'アチーブメント']) {
      expect(find.text(hidden), findsNothing);
    }
    // 農地は冒険のすぐ下、活動はバトルのすぐ上。ログインの画面は無い。
    const labels = [
      'ホーム',
      'チャット',
      'データ検索',
      'プレイヤー記録',
      'キャラクター記録',
      'キャラクター作成',
      '冒険',
      '農地',
      '活動',
      'バトル',
      'エリア情報',
      'ルール',
      '管理者',
    ];
    expect([for (final section in AppSection.menu) section.label], labels);
    final tops = [
      for (final label in labels) tester.getTopLeft(find.text(label)).dy,
    ];
    expect(tops, [...tops]..sort());
    expect(find.text('ログイン'), findsNothing);

    // 項目が増えて画面の下に出ることがあるので、見える所まで動かしてから押す
    await tester.ensureVisible(find.text('バトル'));
    await tester.pump();
    await tester.tap(find.text('バトル'));
    await tester.pump();

    expect(picked, AppSection.battle);
    menu.dispose();
  });
}
