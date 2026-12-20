import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/widgets/battle/battle_events.dart';
import 'package:raspberry_garden/widgets/battle/battle_unit.dart';
import 'package:raspberry_garden/widgets/character/character_icon.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

BattleActor _ally(String id, String name) => BattleActor.fromJson({
  'id': id,
  'name': name,
  'team': '味方',
  'state': '行動前',
  'resources': [],
  'buffs': [],
});

void main() {
  testWidgets('緊急停止は小さく出し、押すと知らせる', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(_host(BattleEmergencyClose(onTap: () => tapped++)));

    expect(find.text('緊急停止'), findsOneWidget);
    await tester.tap(find.text('緊急停止'));
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('ログは押したときに知らせる（普段は開かない補助の機能）', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(_host(BattleLogButton(onTap: () => tapped++)));

    expect(find.text('ログ'), findsOneWidget);
    await tester.tap(find.text('ログ'));
    await tester.pump();
    expect(tapped, 1);
  });

  testWidgets('スキルの成否は、そのキャラクターの上に出す', (tester) async {
    await tester.pumpWidget(
      _host(
        BattleUnit(
          actor: _ally('a', 'アイ'),
          callouts: const [
            BattleCallout(
              id: 1,
              text: '《ヒール》成功',
              tone: BattleTone.success,
              actorId: 'a',
            ),
          ],
        ),
      ),
    );

    expect(find.text('《ヒール》成功'), findsOneWidget);
  });

  testWidgets('今の番の人は名前に▶が付く', (tester) async {
    await tester.pumpWidget(
      _host(BattleUnit(actor: _ally('a', 'アイ'), acting: true)),
    );

    expect(find.text('▶ アイ'), findsOneWidget);
  });

  testWidgets('アイコンが無いプレイヤーは決まった絵を出し、読み込むまでは頭文字の丸を出す', (tester) async {
    await tester.pumpWidget(_host(BattleUnit(actor: _ally('a', 'アイ'))));

    expect(find.text('ア'), findsOneWidget);
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as NetworkImage).url, defaultCharacterIconUrl);
  });

  testWidgets('顔アイコンが決まっていないキャラクターの丸は、決まった絵を出す', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: CharacterAvatar(name: 'アイ')),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect((image.image as NetworkImage).url, defaultCharacterIconUrl);
  });

  test('Discord の既定のアイコンは、決まった絵に置き換える', () {
    expect(
      isDiscordDefaultAvatarUrl('https://cdn.discordapp.com/embed/avatars/3.png'),
      isTrue,
    );
    expect(
      isDiscordDefaultAvatarUrl('https://cdn.discordapp.com/avatars/1/abc.png'),
      isFalse,
    );
  });

  test('エネミーのアイコンは名前の絵、無ければ A・B などを除いた名前の絵', () {
    const base = 'https://pub-4017f1c1663145c19038f1fb2b0f1c26.r2.dev/enemy/';
    expect(enemyIconUrls('アクシスディア'), [
      '$base%E3%82%A2%E3%82%AF%E3%82%B7%E3%82%B9%E3%83%87%E3%82%A3%E3%82%A2.webp',
    ]);
    expect(enemyIconUrls('ゴブリンB'), [
      '$base${Uri.encodeComponent('ゴブリンB')}.webp',
      '$base${Uri.encodeComponent('ゴブリン')}.webp',
    ]);
    expect(
      enemyIconUrls('ゴブリン27').last,
      '$base${Uri.encodeComponent('ゴブリン')}.webp',
    );
    expect(enemyIconUrls('  '), isEmpty);
  });

  testWidgets('エネミーはアイコンを読み込むまで頭文字の丸を出す', (tester) async {
    final enemy = BattleActor.fromJson({
      'id': 'e',
      'name': 'ゴブリンA',
      'team': '敵',
      'state': '行動前',
      'resources': [],
      'buffs': [],
    });
    await tester.pumpWidget(_host(BattleUnit(actor: enemy)));

    expect(find.byType(Image), findsWidgets);
    expect(find.text('ゴ'), findsOneWidget);
  });
}
