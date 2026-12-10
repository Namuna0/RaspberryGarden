import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/models/character.dart';
import 'package:raspberry_garden/models/discord_message.dart';

void main() {
  group('DiscordMessage', () {
    test('JSON から作る。appUserId が無ければ Bot の発言', () {
      final bot = DiscordMessage.fromJson({
        'user': 'GM',
        'content': '132 ダメージ！',
        'time': '2026-12-10T09:03:00Z',
        'appUserId': null,
      });
      final mine = DiscordMessage.fromJson({
        'user': '【Raspberry Garden】',
        'content': 'やった！',
        'time': '2026-12-10T09:04:00Z',
        'appUserId': 'me',
      });

      expect(bot.isFromApp, isFalse);
      expect(mine.isFromApp, isTrue);
      expect(mine.appUserId, 'me');
    });

    test('中身が同じなら等しい（一覧が変わったかの判定に使う）', () {
      final a = DiscordMessage.fromJson({'user': 'GM', 'content': 'x', 'time': '2026-12-10T09:03:00Z'});
      final b = DiscordMessage.fromJson({'user': 'GM', 'content': 'x', 'time': '2026-12-10T09:03:00Z'});
      final c = DiscordMessage.fromJson({'user': 'GM', 'content': 'y', 'time': '2026-12-10T09:03:00Z'});

      expect(a, equals(b));
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(equals(c)));
    });
  });

  group('BattleStatus', () {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'turn': 2,
      'activeTeam': '敵',
      'actionable': ['ゴブリンアーチャー'],
      'actors': [
        {
          'id': 'e1',
          'name': 'ゴブリンアーチャー',
          'team': '敵',
          'resources': [
            {'name': 'HP', 'value': 132, 'max': 180},
          ],
        },
        {
          'id': 'p1',
          'name': 'ミルフィ',
          'team': '味方',
          'resources': [
            {'name': 'HP', 'value': 22, 'max': 30},
            {'name': 'MP', 'value': 12, 'max': 20},
          ],
        },
      ],
    });

    test('戦況を読む', () {
      expect(status.inCombat, isTrue);
      expect(status.turn, 2);
      expect(status.activeTeam, '敵');
      expect(status.actionable, ['ゴブリンアーチャー']);
      expect(status.actors, hasLength(2));
    });

    test('味方かどうか、HP、資源の名前での取り出し', () {
      final enemy = status.actors[0];
      final ally = status.actors[1];

      expect(enemy.isAlly, isFalse);
      expect(ally.isAlly, isTrue);
      expect(enemy.hp, 132);
      expect(ally.resource('MP')?.max, 20);
      expect(ally.resource('SAN'), isNull);
    });

    test('戦闘が無いときは inCombat が false', () {
      final none = BattleStatus.fromJson({'inCombat': false});

      expect(none.inCombat, isFalse);
      expect(none.actors, isEmpty);
    });
  });

  group('CharacterText', () {
    test('「✥ページN」からページ番号を読む', () {
      const text = CharacterText(name: 'ミルフィ', text: '所持金 1,250\n✥ページ2\n');

      expect(text.page, 2);
    });

    test('ページの印が無ければ null', () {
      const text = CharacterText(name: 'ミルフィ', text: '●ステータス\n');

      expect(text.page, isNull);
    });
  });

  group('CurrentCharacter', () {
    test('ログインしていないとき', () {
      final c = CurrentCharacter.fromJson({'loggedIn': false, 'name': null});

      expect(c.loggedIn, isFalse);
      expect(c.name, isNull);
    });
  });
}
