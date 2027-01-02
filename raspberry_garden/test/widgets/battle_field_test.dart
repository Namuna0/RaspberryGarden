import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_actor_dialog.dart';
import 'package:raspberry_garden/widgets/battle/battle_events.dart';
import 'package:raspberry_garden/widgets/adventure/area_parts.dart';
import 'package:raspberry_garden/widgets/battle/battle_field.dart';
import 'package:raspberry_garden/widgets/battle/battle_unit.dart';

BattleActor _actor(
  String id,
  String name,
  String team, {
  bool approached = false,
  List<String> buffs = const [],
  double? defense,
}) {
  return BattleActor(
    approached: approached,
    defense: defense,
    id: id,
    name: name,
    team: team,
    isNpc: team == '敵',
    mine: false,
    state: '',
    act: 0,
    resources: const [BattleResource(name: 'HP', value: 10, max: 10)],
    buffs: buffs,
  );
}

/// [name] のゲージの棒（後ろの影と、手前の棒）。
Finder _barsOf(String name) => find.descendant(
  of: find.ancestor(of: find.textContaining(RegExp('^$name ')), matching: find.byType(ClipRRect)).first,
  matching: find.byType(FractionallySizedBox),
);

void main() {
  testWidgets('HP のゲージの色は、エネミーも味方も同じ（影の色も同じ）', (tester) async {
    final colors = <List<Color>>[];
    for (final team in ['敵', '味方']) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BattleUnit(key: ValueKey(team), actor: _actor('x', 'ミルフィ', team), width: 120),
          ),
        ),
      );
      await tester.pumpAndSettle();
      colors.add([
        for (final box in tester.widgetList<FractionallySizedBox>(_barsOf('HP')))
          (box.child! as ColoredBox).color,
      ]);
    }
    expect(colors.first, hasLength(2));
    expect(colors.first, colors.last);
  });

  testWidgets('連戦で同じ名前の次のエネミーが出たら、前の空のゲージを引き継がず、はじめから満ちている', (tester) async {
    Future<void> show(double hp) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BattleUnit(
            actor: BattleActor(
              id: 'スライム',
              name: 'スライム',
              team: '敵',
              isNpc: true,
              mine: false,
              state: '',
              act: 0,
              resources: [BattleResource(name: 'HP', value: hp, max: 100)],
              buffs: const [],
            ),
            width: 120,
            active: false,
          ),
        ),
      ),
    );
    await show(100);
    await show(0);
    await tester.pumpAndSettle();
    await show(100);
    await tester.pump();
    final bars = tester.widgetList<FractionallySizedBox>(
      _barsOf('HP'),
    );
    expect(bars.map((b) => b.widthFactor), [1, 1]);
    await tester.pumpAndSettle();
  });

  testWidgets('減ったゲージは淡い影を残して追い、増えるゲージは明るい色が先に伸びる', (tester) async {
    Future<void> show(double hp) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BattleUnit(
            actor: BattleActor(
              id: 'A',
              name: 'ミルフィ',
              team: '味方',
              isNpc: false,
              mine: true,
              state: '',
              act: 0,
              resources: [BattleResource(name: 'HP', value: hp, max: 100)],
              buffs: const [],
            ),
            width: 120,
            active: false,
          ),
        ),
      ),
    );
    // 後ろの棒（影・明るい色）と、手前の棒の、いまの長さと色
    List<(double, Color)> bars() => [
      for (final box in tester.widgetList<FractionallySizedBox>(
        _barsOf('HP'),
      ))
        if (box.child case final ColoredBox bar) (box.widthFactor!, bar.color),
    ];

    await show(100);
    await tester.pumpAndSettle();
    await show(40);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    var [back, front] = bars();
    expect(back.$1, closeTo(1, .001));
    expect(front.$1, closeTo(.4, .001));
    expect(back.$2.computeLuminance(), greaterThan(front.$2.computeLuminance()));
    await tester.pumpAndSettle();
    expect(bars().map((b) => b.$1), everyElement(closeTo(.4, .001)));

    await show(90);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    [back, front] = bars();
    expect(back.$1, closeTo(.9, .001));
    expect(front.$1, closeTo(.4, .001));
    expect(back.$2.computeLuminance(), greaterThan(front.$2.computeLuminance()));
    await tester.pumpAndSettle();
    expect(bars().map((b) => b.$1), everyElement(closeTo(.9, .001)));
  });

  testWidgets('戦場の枠の背景に、戦場の絵を出す', (tester) async {
    final status = BattleStatus(
      inCombat: true,
      started: true,
      actors: [_actor('e1', 'ゴブリン', '敵'), _actor('p1', 'ミルフィ', '味方')],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            height: 400,
            child: BattleField(status: status, floats: const []),
          ),
        ),
      ),
    );

    // エリアが分からないときは、戦場の絵を出す
    final image = tester.widget<Image>(
      find.descendant(
        of: find.byType(BattleBackdrop),
        matching: find.byType(Image),
      ),
    );
    expect((image.image as AssetImage).assetName, battleFieldImage);
    expect(image.fit, BoxFit.cover);
    // 絵のファイルが、アプリに入っている（読み込める）こと
    final data = await tester.runAsync(() => rootBundle.load(battleFieldImage));
    expect(data!.lengthInBytes, greaterThan(1000));
    expect(find.text('ゴブリン'), findsOneWidget);
    expect(find.text('ミルフィ'), findsOneWidget);
  });

  Widget field(
    BattleStatus status, {
    List<BattleCallout> callouts = const [],
    List<BattleCallout> notes = const [],
  }) => MaterialApp(
    home: Scaffold(
      body: SizedBox(
        width: 360,
        height: 520,
        child: BattleField(
          status: status,
          floats: const [],
          callouts: callouts,
          notes: notes,
        ),
      ),
    ),
  );

  testWidgets('キャラクターを長押しすると、HP・防御点・付与されている状態の窓が開く', (tester) async {
    final status = BattleStatus(
      inCombat: true,
      started: true,
      actors: [
        _actor('e1', 'ゴブリン', '敵'),
        _actor(
          'p1',
          'ミルフィ',
          '味方',
          approached: true,
          defense: 4,
          buffs: const ['祝福', '毒×2'],
        ),
      ],
    );
    await tester.pumpWidget(field(status));

    await tester.longPress(find.text('ミルフィ'));
    await tester.pumpAndSettle();

    final dialog = find.byType(BattleActorDialog);
    expect(dialog, findsOneWidget);
    Finder inDialog(String text) =>
        find.descendant(of: dialog, matching: find.text(text));
    expect(inDialog('ミルフィ'), findsOneWidget);
    expect(inDialog('HP'), findsOneWidget);
    expect(inDialog('10 / 10'), findsOneWidget);
    expect(inDialog('防御点'), findsOneWidget);
    expect(inDialog('4'), findsOneWidget);
    expect(inDialog('《接近》'), findsOneWidget);
    expect(inDialog('《祝福》'), findsOneWidget);
    expect(inDialog('《毒×2》'), findsOneWidget);

    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
  });

  testWidgets('《接近》状態のキャラクターは、アイコンが一歩前（戦場の中央の側）へ出る', (tester) async {
    BattleStatus status({required bool approached}) => BattleStatus(
      inCombat: true,
      started: true,
      actors: [
        _actor('e1', 'ゴブリン', '敵', approached: approached),
        _actor('p1', 'ミルフィ', '味方', approached: approached),
      ],
    );
    // アイコン（頭文字の丸）の位置。
    double iconY(String initial) => tester.getCenter(find.text(initial)).dy;

    await tester.pumpWidget(field(status(approached: false)));
    await tester.pumpAndSettle();
    final enemyBack = iconY('ゴ');
    final allyBack = iconY('ミ');

    await tester.pumpWidget(field(status(approached: true)));
    await tester.pumpAndSettle();
    // エネミー（上の列）は下へ、味方（下の列）は上へ、同じ幅だけ出る（戦場が少し縮むことがあるので、幅はおおよそで見る）。
    expect(iconY('ゴ') - enemyBack, closeTo(BattleUnit.stepForward, 1.5));
    expect(allyBack - iconY('ミ'), closeTo(BattleUnit.stepForward, 1.5));
  });

  testWidgets('演出（衝撃・スキルの知らせ・戦場の上の知らせ）が出ても、アイコンの位置は動かない', (tester) async {
    BattleStatus status({required bool approached}) => BattleStatus(
      inCombat: true,
      started: true,
      actors: [
        _actor('e1', 'ゴブリン', '敵', approached: approached),
        _actor('p1', 'ミルフィ', '味方', approached: approached),
      ],
    );
    Offset icon(String initial) => tester.getCenter(find.text(initial));
    const effects = [
      BattleCallout(
        id: 1,
        text: '',
        tone: BattleTone.neutral,
        actorId: 'e1',
        impact: BattleImpact.physical,
      ),
      BattleCallout(
        id: 2,
        text: '',
        tone: BattleTone.neutral,
        actorId: 'p1',
        impact: BattleImpact.magic,
      ),
      BattleCallout(
        id: 3,
        text: '《ヒール》成功',
        tone: BattleTone.success,
        actorId: 'p1',
      ),
      BattleCallout(id: 4, text: '接近', tone: BattleTone.neutral, actorId: 'e1'),
    ];

    for (final approached in [false, true]) {
      await tester.pumpWidget(field(status(approached: approached)));
      await tester.pumpAndSettle();
      final enemy = icon('ゴ');
      final ally = icon('ミ');

      await tester.pumpWidget(
        field(
          status(approached: approached),
          callouts: effects,
          notes: const [
            BattleCallout(id: 5, text: '進行：2/5', tone: BattleTone.neutral),
          ],
        ),
      );
      // 衝撃が出ているあいだ（揺れの無いとき）も、位置は同じ。
      await tester.pump(const Duration(milliseconds: 100));
      expect(icon('ゴ'), enemy, reason: '接近=$approached のエネミー');
      expect(icon('ミ'), ally, reason: '接近=$approached の味方');

      await tester.pumpAndSettle();
      await tester.pumpWidget(field(status(approached: approached)));
      await tester.pumpAndSettle();
      expect(icon('ゴ'), enemy);
      expect(icon('ミ'), ally);
    }
  });

  testWidgets('攻撃を受けた人のアイコンに、物理は赤、魔法は青の衝撃を出して、消える', (tester) async {
    final status = BattleStatus(
      inCombat: true,
      started: true,
      actors: [_actor('e1', 'ゴブリン', '敵'), _actor('p1', 'ミルフィ', '味方')],
    );
    Color? burstColor(String name) {
      final paints = tester.widgetList<CustomPaint>(
        find.descendant(
          of: find.ancestor(
            of: find.text(name),
            matching: find.byType(BattleUnit),
          ),
          matching: find.byType(CustomPaint),
        ),
      );
      for (final paint in paints) {
        final painter = paint.painter;
        if (painter != null &&
            painter.runtimeType.toString() == '_ImpactPainter') {
          return (painter as dynamic).color as Color;
        }
      }
      return null;
    }

    await tester.pumpWidget(field(status));
    expect(burstColor('ゴブリン'), isNull);

    await tester.pumpWidget(
      field(
        status,
        callouts: const [
          BattleCallout(
            id: 1,
            text: '',
            tone: BattleTone.neutral,
            actorId: 'e1',
            impact: BattleImpact.physical,
          ),
          BattleCallout(
            id: 2,
            text: '',
            tone: BattleTone.neutral,
            actorId: 'p1',
            impact: BattleImpact.magic,
          ),
        ],
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    final physical = burstColor('ゴブリン')!;
    final magic = burstColor('ミルフィ')!;
    expect(physical.r, greaterThan(physical.b));
    expect(magic.b, greaterThan(magic.r));
    expect(tester.takeException(), isNull);

    await tester.pumpAndSettle();
    await tester.pumpWidget(field(status));
    expect(burstColor('ゴブリン'), isNull);
  });

  testWidgets('戦場の絵は、半分だけ透かす', (tester) async {
    final status = BattleStatus(
      inCombat: true,
      started: true,
      actors: [_actor('e1', 'ゴブリン', '敵')],
    );
    await tester.pumpWidget(field(status));
    final opacity = tester.widget<Opacity>(
      find.descendant(
        of: find.byType(BattleBackdrop),
        matching: find.byType(Opacity),
      ),
    );
    expect(opacity.opacity, 0.5);
  });

  test('エリアの背景の絵の URL は「エリア名.jpg」。層のあるエリアは、層を除いた名前も試す', () {
    expect(areaImageUrls('エッカの森（中腹）'), [
      'https://pub-4017f1c1663145c19038f1fb2b0f1c26.r2.dev/area/%E3%82%A8%E3%83%83%E3%82%AB%E3%81%AE%E6%A3%AE%EF%BC%88%E4%B8%AD%E8%85%B9%EF%BC%89.jpg',
    ]);
    expect(areaImageUrls('ザナツダンジョン-旧市街-'), [
      '$areaImageBase${Uri.encodeComponent('ザナツダンジョン-旧市街-')}.jpg',
      '$areaImageBase${Uri.encodeComponent('ザナツダンジョン')}.jpg',
    ]);
    // 階層の番号が付いたエリアは、番号を除いたエリアの絵を使う
    expect(
      areaImageUrls('無淵の花園-6-').last,
      '$areaImageBase${Uri.encodeComponent('無淵の花園')}.jpg',
    );
    expect(
      areaImageUrls('金翫洞穴-第3層-').last,
      '$areaImageBase${Uri.encodeComponent('金翫洞穴')}.jpg',
    );
    expect(areaImageUrls(''), isEmpty);
  });

  testWidgets('エリアの絵を読み込めないときは、戦場の絵を出す', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SizedBox(
          width: 300,
          height: 200,
          child: BattleBackdrop(area: 'エッカの森（中腹）'),
        ),
      ),
    );
    // 読み込み中も、戦場の絵を出しておく
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is NetworkImage),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == battleFieldImage,
      ),
      findsOneWidget,
    );
    // テストでは通信できない（読み込みに失敗する）。失敗しても、戦場の絵のまま
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName == battleFieldImage,
      ),
      findsOneWidget,
    );
  });

  testWidgets('エリアの大きな絵は、読み込んでいる間も、絵が無いときも、何も出さない', (tester) async {
    final fieldImage = find.byWidgetPredicate(
      (w) =>
          w is Image &&
          w.image is AssetImage &&
          (w.image as AssetImage).assetName == battleFieldImage,
    );
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: AreaHero(name: 'エッカの森（中腹）')),
      ),
    );
    expect(find.text('エッカの森（中腹）'), findsOneWidget);
    expect(fieldImage, findsNothing);
    // テストでは通信できない（読み込みに失敗する）
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(fieldImage, findsNothing);
  });
}
