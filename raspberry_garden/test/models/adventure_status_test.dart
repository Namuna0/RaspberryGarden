import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/adventure_status.dart';
import 'package:raspberry_garden/models/battle_status.dart';

void main() {
  test('冒険の状態を読む（エリア・施設・案内）', () {
    final s = AdventureStatus.fromJson({
      'name': 'ゾルファ',
      'area': {
        'name': 'アルゼーペン',
        'region': 'マーゼランド王国',
        'categories': ['町'],
        'town': true,
        'flavor': '港の町。',
        'facilities': [
          {
            'name': '酒場宿',
            'actions': ['宿泊', '食事'],
          },
        ],
      },
      'battle': false,
      'prompt': {
        'text': '<@1>\n>> 使用するスキルを選択してください。',
        'forMe': true,
        'choices': [
          {'value': '1', 'label': '宿泊・酒場宿（50ジルダ）'},
        ],
      },
    });
    expect(s.name, 'ゾルファ');
    expect(s.area.town, isTrue);
    expect(s.area.region, 'マーゼランド王国');
    expect(s.area.facilities.single.actions, ['宿泊', '食事']);
    expect(s.hasMenu, isTrue);
  });

  test('案内が無い・エリアが無いときも読める', () {
    final s = AdventureStatus.fromJson({'name': 'A', 'battle': true});
    expect(s.area.name, '');
    expect(s.battle, isTrue);
    expect(s.prompt, isNull);
    expect(s.hasMenu, isFalse);
  });

  test('宣言の確認は一覧ではない', () {
    final s = AdventureStatus.fromJson({
      'name': 'A',
      'area': {'name': 'X'},
      'prompt': {
        'text': '《採取》を宣言します。',
        'kind': 'declaration',
        'forMe': true,
        'buttons': [
          {'label': '宣言', 'command': '?y'},
        ],
      },
    });
    expect(s.hasMenu, isFalse);
  });

  test('宣言の一覧を種類と施設ごとにまとめ、料金を読む', () {
    const choices = [
      BattleChoice(value: '1', label: '《ヒール》'),
      BattleChoice(value: '2', label: '購入・市場・ポーション×1（20ジルダ）'),
      BattleChoice(value: '3', label: '進行・通常エンカウント'),
      BattleChoice(value: '4', label: '宿泊・酒場宿（50ジルダ）'),
      BattleChoice(value: '5', label: '購入・道具屋・ロープ×1（5ジルダ）'),
      BattleChoice(value: '6', label: '購入・市場・薬草×3（12ジルダ）'),
      BattleChoice(value: '7', label: '採取・薬草'),
      BattleChoice(value: '8', label: '捕獲・小さな影'),
    ];
    final groups = groupAdventureChoices(choices);
    expect(
      [for (final g in groups) (g.kind, g.title)],
      [
        (AdventureChoiceKind.lodging, '宿泊'),
        (AdventureChoiceKind.shop, '市場'),
        (AdventureChoiceKind.shop, '道具屋'),
        (AdventureChoiceKind.progress, '進行'),
        (AdventureChoiceKind.gathering, '採取'),
        (AdventureChoiceKind.capture, '捕獲'),
        (AdventureChoiceKind.skill, 'スキル'),
      ],
    );
    final lodging = groups[0].choices.single;
    expect(lodging.title, '酒場宿に泊まる');
    expect(lodging.price, 50);
    expect(lodging.value, '4');
    expect(
      [for (final c in groups[1].choices) (c.title, c.price)],
      [('ポーション×1', 20), ('薬草×3', 12)],
    );
    expect(groups[3].choices.single.title, '通常エンカウント');
    expect(groups[3].choices.single.price, isNull);
    expect(groups[4].choices.single.title, '薬草');
    expect(groups[6].choices.single.title, '《ヒール》');
  });
}
