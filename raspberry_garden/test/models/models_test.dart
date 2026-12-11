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

    test('自分の発言かどうかは、Bot の印（mine）で決める。ほかの人の利用者 ID は受け取らない', () {
      final mine = DiscordMessage.fromJson({
        'user': '【Raspberry Garden】ゾルファ',
        'content': 'やった！',
        'time': '2026-12-10T09:04:00Z',
        'fromApp': true,
        'mine': true,
      });
      final others = DiscordMessage.fromJson({
        'user': '【Raspberry Garden】ピッピ',
        'content': 'おめでとう',
        'time': '2026-12-10T09:05:00Z',
        'fromApp': true,
        'mine': false,
      });
      final discord = DiscordMessage.fromJson({
        'user': 'GM',
        'content': '132 ダメージ！',
        'time': '2026-12-10T09:03:00Z',
        'fromApp': false,
        'mine': false,
      });

      expect(mine.isMine('me'), isTrue);
      expect(others.isMine('me'), isFalse);
      expect(discord.isMine('me'), isFalse);
      expect(mine.isFromApp, isTrue);
      expect(others.isFromApp, isTrue);
      expect(discord.isFromApp, isFalse);
      expect(others.appUserId, isNull);
    });

    test('印を返さない古い Bot のときは、利用者 ID を比べて自分の発言を決める', () {
      final mine = DiscordMessage.fromJson({
        'user': '【Raspberry Garden】',
        'content': 'やった！',
        'time': '2026-12-10T09:04:00Z',
        'appUserId': 'me',
      });
      final bot = DiscordMessage.fromJson({
        'user': 'GM',
        'content': 'x',
        'time': '2026-12-10T09:03:00Z',
        'appUserId': null,
      });

      expect(mine.isMine('me'), isTrue);
      expect(mine.isMine('someone-else'), isFalse);
      expect(bot.isMine('me'), isFalse);
    });

    test('自分の発言の印が変わったら、別の中身として扱う（一覧を描き直す）', () {
      Map<String, dynamic> json(bool mine) => {
            'user': '【Raspberry Garden】',
            'content': 'x',
            'time': '2026-12-10T09:03:00Z',
            'fromApp': true,
            'mine': mine,
          };

      expect(DiscordMessage.fromJson(json(true)), equals(DiscordMessage.fromJson(json(true))));
      expect(DiscordMessage.fromJson(json(true)), isNot(equals(DiscordMessage.fromJson(json(false)))));
    });

    test('中身が同じなら等しい（一覧が変わったかの判定に使う）', () {
      final a = DiscordMessage.fromJson({
        'user': 'GM',
        'content': 'x',
        'time': '2026-12-10T09:03:00Z',
      });
      final b = DiscordMessage.fromJson({
        'user': 'GM',
        'content': 'x',
        'time': '2026-12-10T09:03:00Z',
      });
      final c = DiscordMessage.fromJson({
        'user': 'GM',
        'content': 'y',
        'time': '2026-12-10T09:03:00Z',
      });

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

  group('BattleStatus（探索の終わり・途中）', () {
    test('遭遇なしで終わった戦況：戦闘の画面は出さず、前回の結果を読む', () {
      final done = BattleStatus.fromJson({
        'inCombat': false,
        'finished': true,
        'lastRun': 'アルゼーペン近郊　進行：5/5（完了）',
      });

      expect(done.inCombat, isFalse);
      expect(done.finished, isTrue);
      expect(done.lastRun, 'アルゼーペン近郊　進行：5/5（完了）');
      expect(BattleStatus.fromJson({'inCombat': false}).finished, isFalse);
    });

    test('探索の途中（エリア未定）は進行だけを読む', () {
      final walking = BattleStatus.fromJson({
        'inCombat': true,
        'started': false,
        'area': '',
        'progress': '進行：2/5',
      });

      expect(walking.area, isEmpty);
      expect(walking.progress, '進行：2/5');
      expect(walking.finished, isFalse);
    });
  });

  group('BattlePrompt', () {
    test('名前の選択肢・ボタン・複数選択の数を読み、宛先（<@番号>）は画面に出さない', () {
      final status = BattleStatus.fromJson({
        'inCombat': true,
        'started': true,
        'isHost': true,
        'area': 'アルゼーペン近郊',
        'enemies': ['チルピッピA', 'チルピッピB'],
        'party': ['ピッピ'],
        'prompt': {
          'text': '<@123> ピッピ\n>> 使用するスキルを選択してください。',
          'choices': [
            {'value': '1', 'label': 'マナアロー'},
            {'value': '2', 'label': 'ヒール'},
          ],
          'maxSelections': 2,
          'buttons': [
            {'label': '取消', 'command': '?n', 'style': 'Danger'},
          ],
        },
      });
      final prompt = status.prompt!;

      expect(status.isHost, isTrue);
      expect(status.area, 'アルゼーペン近郊');
      expect(status.enemies, ['チルピッピA', 'チルピッピB']);
      expect(status.party, ['ピッピ']);
      expect(prompt.text, 'ピッピ\n>> 使用するスキルを選択してください。');
      expect(prompt.choices.map((c) => c.label), ['マナアロー', 'ヒール']);
      expect(prompt.choices.first.value, '1');
      expect(prompt.multi, isTrue);
      expect(prompt.buttons.single.command, '?n');
      expect(prompt.buttons.single.style, 'danger');
    });

    test('操作の書き方（?battle start など）は画面の文章から外し、入力の案内の丸かっこだけ消す', () {
      final prompt = BattlePrompt.fromJson({
        'text':
            '<@1> 参加者を集めています\n>> 今の戦闘を始めるには ?battle start\n>> 番号を入力してください。（?s 番号）',
      });

      expect(prompt.text, '参加者を集めています\n>> 番号を入力してください。');
    });

    test('案内が無いときは null、選べる数は1未満にならない', () {
      final none = BattleStatus.fromJson({'inCombat': true, 'started': false});
      final odd = BattlePrompt.fromJson({'text': 'x', 'maxSelections': 0});

      expect(none.prompt, isNull);
      expect(odd.maxSelections, 1);
      expect(odd.multi, isFalse);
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
