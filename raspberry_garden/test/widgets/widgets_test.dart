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

  test('データの文章：見出しになるのは題名と、中に書かれたデータの名前だけ', () {
    const exam = '- 《火の試験》：10回連続：《魔法の基礎》 目標値49を7回以上達成で称号《燃える知識》を習得';
    final lines = DataTextView.linesOf(
      '王国：《港町》\n〈町エリア〉\n\n✥学院\n\n●試験\n$exam\n- 1～15：《小さな竜》×1とエンカウント\n'
      '《釣り竿》：36ジルダ\n《北の森》, 《南の森》\n――――\n波の音がする。\n《釣り竿》を貸してくれる。\n\n'
      '●貸し出し\n【料金】6ジルダ\n\n《体当たり》\n〈攻撃〉',
    );

    expect(
      [
        for (final (kind, line) in lines)
          if (kind != DataLineKind.blank) (kind, line),
      ],
      [
        (DataLineKind.title, '王国：《港町》'),
        (DataLineKind.categories, '〈町エリア〉'),
        (DataLineKind.plain, '✥学院'),
        (DataLineKind.bullet, '●試験'),
        (DataLineKind.plain, exam),
        (DataLineKind.plain, '- 1～15：《小さな竜》×1とエンカウント'),
        (DataLineKind.plain, '《釣り竿》：36ジルダ'),
        (DataLineKind.plain, '《北の森》, 《南の森》'),
        (DataLineKind.divider, '――――'),
        (DataLineKind.flavor, '波の音がする。'),
        (DataLineKind.flavor, '《釣り竿》を貸してくれる。'),
        (DataLineKind.bullet, '●貸し出し'),
        (DataLineKind.label, '【料金】6ジルダ'),
        (DataLineKind.name, '《体当たり》'),
        (DataLineKind.categories, '〈攻撃〉'),
      ],
    );
  });

  test('データの文章：持ち主と同じ名前のスキルは中の名前、同じ名前の別のデータは題名にする', () {
    final kinds = [
      for (final (kind, line) in DataTextView.linesOf(
        '《古い本》\n〈道具〉\n\n●スキル：《古い本》\n【宣言条件】1日3回まで\n\n《古い本》2nd\n〈魔法〉',
      ))
        if (line.contains('《')) kind,
    ];

    expect(kinds, [DataLineKind.title, DataLineKind.name, DataLineKind.title]);
  });

  testWidgets('データの文章：文の途中の《》は、分けずに元の文のまま、本文の大きさで出す', (tester) async {
    const exam = '- 《火の試験》：10回連続：《魔法の基礎》 目標値49を7回以上達成で称号《燃える知識》を習得';
    await tester.pumpWidget(
      _host(const DataTextView(text: '《港町》\n$exam\n《釣り竿》：36ジルダ')),
    );

    double sizeOf(String text) =>
        tester.widget<Text>(find.text(text)).style?.fontSize ??
        (tester.widget<Text>(find.text(text)).textSpan! as TextSpan)
            .style!
            .fontSize!;
    expect(sizeOf(exam), 13.5);
    expect(sizeOf('《釣り竿》：36ジルダ'), 13.5);
    expect(sizeOf('✿ 港町'), lessThan(18));
  });

  testWidgets('キャラクターの文章：説明の続く《名前》は、左右に分けずに続けて出す', (tester) async {
    await tester.pumpWidget(
      _host(
        const SizedBox(
          width: 320,
          child: CharacterTextView(
            text: '●占い効果\n《星の導き》採取の発動ロールの達成値を、今日の終わりまで5上昇させる。',
          ),
        ),
      ),
    );

    expect(find.text('《星の導き》採取の発動ロールの達成値を、今日の終わりまで5上昇させる。'), findsOneWidget);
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

  testWidgets('戦場の1体：ACT もゲージにして HP などの上に出し、資源の文字はバーの中に入れる', (tester) async {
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
    final hp = tester.getRect(find.text('HP 22/30'));
    expect(act.top, greaterThanOrEqualTo(name.bottom));
    expect(act.bottom, lessThanOrEqualTo(hp.top));
    expect((act.center.dx - icon.center.dx).abs(), lessThan(1));
    // ACT はターンの開始時に 10 得るので、10 を満タンとして残りを塗る
    final fills = tester.widgetList<FractionallySizedBox>(
      find.descendant(
        of: find.ancestor(of: find.text('ACT 4'), matching: find.byType(ClipRRect)).first,
        matching: find.byType(FractionallySizedBox),
      ),
    );
    expect(fills.map((b) => b.widthFactor), everyElement(closeTo(.4, .001)));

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
    // スキル習得も、キャラクター記録のステータスから開く。
    for (final hidden in ['所有品', '装備', '農地記録', 'ハウジング記録', 'アチーブメント', 'スキル習得']) {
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
