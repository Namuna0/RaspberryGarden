import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/character_creation.dart';

/// テスト用の一覧（Bot の /api/character/creation-data と同じ形）。
CreationData creationTestData() => CreationData.fromJson(creationTestJson());

/// [creationTestData] の元の JSON。
Map<String, dynamic> creationTestJson() => {
  // 初期所有品の記録先に選べるリストと、所持金にも入れられる硬貨
  'storageLists': ['装備', '貴重品', 'レシピ', '道具', '素材', '農業', 'ハウジング'],
  'coins': {'ジルダ銅貨': 1, 'ジルダ銀貨': 12, 'ジルダ金貨': 144, 'ジルダ聖銀貨': 1728},
  'startArea': 'アルゼーペン',
  // ルールの初期所有品（サーバーが返す）
  'startingItems': [
    {'name': 'ジルダ金貨', 'count': 3},
    {'name': '精霊石', 'count': 20},
    {'name': '封じられた精霊石', 'count': 30},
  ],
  'races': [
    {
      'name': '北方人',
      'kinds': ['人間'],
      'ability': {'生命': 10, '筋力': 10},
      'element': <String, int>{},
      'skills': ['ハイランダー', '不屈の胆力'],
      'traits': <String>[],
      'traitChoices': 0,
      'prohibited': <String>[],
      'restricted': false,
    },
    {
      'name': '人魚',
      'kinds': ['獣人', '水棲'],
      'ability': {'精神': 20, '魔力': 10, '敏捷': -10},
      'element': {'火': -10, '水': 200},
      'skills': ['溺惑の唄', '静謐の唄'],
      'traits': ['水棲'],
      'traitChoices': 0,
      'prohibited': ['フロムエタナティア', '霊獣'],
      'restricted': false,
    },
  ],
  'commons': [
    {
      'name': '獣人',
      'kinds': <String>[],
      'ability': <String, int>{},
      'element': <String, int>{},
      'skills': ['ワイルドセンス'],
      'traits': ['フロムウタレア', 'フロムエタナティア', '霊獣'],
      'traitChoices': 1,
      'prohibited': <String>[],
      'restricted': false,
    },
  ],
  'classes': [
    {
      'name': '一般',
      'kind': '一般クラス',
      'rank': 0,
      'stats': <String, int>{},
      'skills': ['応急手当'],
    },
    {
      'name': 'ナイト',
      'kind': '戦士クラス',
      'rank': 1,
      'stats': {
        '生命': 16,
        '精神': 13,
        '筋力': 13,
        '知力': 6,
        '魔力': 6,
        '器用': 11,
        '敏捷': 8,
        '感知': 6,
        '魅力': 11,
        '幸運': 9,
      },
      'skills': ['スラッシュ', 'ブロッキング'],
    },
    {
      'name': 'ソルジャー',
      'kind': '戦士クラス',
      'rank': 1,
      'stats': {
        '生命': 13,
        '精神': 11,
        '筋力': 13,
        '知力': 6,
        '魔力': 9,
        '器用': 16,
        '敏捷': 11,
        '感知': 8,
        '魅力': 6,
        '幸運': 6,
      },
      'skills': ['スラッシュ', 'ガードブレイク'],
    },
    {
      'name': 'パラディン',
      'kind': '戦士クラス',
      'rank': 2,
      'stats': {'生命': 20},
      'skills': <String>[],
    },
    {
      'name': 'ウィザード',
      'kind': '魔術師クラス',
      'rank': 1,
      'skills': ['マナチャージ', 'シャドウボルト'],
      'groups': ['魔術師共通スキル'],
    },
    {
      'name': 'ソーサラー',
      'kind': '魔術師クラス',
      'rank': 1,
      'skills': ['無想の魔眼'],
      'groups': ['魔術師共通スキル'],
      'bonusSkills': [
        {
          'category': 'ソーサラースキル',
          'count': 2,
          'outsideLimit': true,
          'skills': ['グレアバースト', 'テレパシー', '千里眼', '無想の魔眼'],
        },
      ],
    },
    {
      'name': '冒険者',
      'kind': '一般クラス',
      'rank': 1,
      'skills': ['ゆびきり'],
      'items': [
        {'name': '冒険者ギルドの証明書-ブロンズ-', 'count': 1},
      ],
    },
  ],
  'skillGroups': [
    {
      'name': '魔術師共通スキル',
      'kind': '魔術師クラス',
      'skills': ['アルクス・ルーキス', 'エンチャントファイア'],
    },
  ],
  'skillRequirements': {
    'シャドウボルト': [
      {
        'type': 'stat',
        'values': ['闇'],
        'min': 50,
      },
    ],
    'エンチャントファイア': [
      {
        'type': 'stat',
        'values': ['火'],
        'min': 60,
      },
    ],
    '無想の魔眼': [
      {
        'type': 'lifePath',
        'values': ['第三の目'],
      },
    ],
    'ゆびきり': [
      {
        'type': 'race',
        'values': ['人間', '鳥人'],
      },
      {
        'type': 'skill',
        'values': ['マナチャージ', '応急手当'],
      },
    ],
  },
  'lifePaths': [
    {'name': '勤勉', 'group': '性格', 'ability': <String, int>{}},
    {
      'name': 'お淑やか',
      'group': '性格',
      'ability': {'生命': -5, '精神': 5, '魅力': 5, '敏捷': -5, '幸運': 5},
      'restricted': true,
      'effects': ['〈唄詠〉及び〈詠唱〉による行為判定を行う際、達成値は×1.1倍される。', 'MP最大値+10'],
      'applied': {
        'exp': 0,
        'det': 0,
        'resourceAdds': {'MP': 10},
        'resourceRates': <String, double>{},
        'freeSkills': <String>[],
      },
    },
    {
      'name': '楽天家',
      'group': '性格',
      'ability': <String, int>{},
      'effects': ['SAN最大値×1.1'],
      'applied': {
        'resourceRates': {'SAN': 1.1},
      },
    },
    {
      'name': '聖女',
      'group': '経歴',
      'ability': <String, int>{},
      'skillChoices': [
        {
          'slots': 1,
          'choose': 1,
          'skills': ['ガーデングレイス', 'マナの天恵'],
        },
      ],
    },
  ],
  'birthPlaces': [
    {
      'name': 'マーゼランド王国',
      'conditions': '',
      'effects': ['経験値と決意を30獲得する。'],
      'restricted': false,
      'applied': {'exp': 30, 'det': 30},
    },
    {
      'name': 'サンザルデ連邦',
      'effects': ['経験値を30獲得する。', '《南ロリア語》を決意消費無しで習得しても良い。'],
      'applied': {
        'exp': 30,
        'freeSkills': ['南ロリア語'],
      },
    },
    {
      'name': '天界',
      'conditions': '自身の種族が《天使》であること',
      'effects': ['〈神聖術〉の習得に必要な消費決意が-6される。'],
      'restricted': true,
    },
  ],
};

/// 記録先が決まっている初期所有品の無い一覧（全部の初期所有品のリストを選ぶ）。
CreationData creationTestDataWithoutFixedLists() => CreationData.fromJson({
  ...creationTestJson(),
  'fixedItemLists': <String, String>{},
});

/// スプレッドシートの「冒険者トニー」の基礎能力値。
const tonyBase = {
  'vit': 69,
  'pow': 62,
  'str': 74,
  'int': 53,
  'mag': 58,
  'dex': 67,
  'agi': 64,
  'sns': 56,
  'app': 48,
  'luk': 60,
};

CharacterDraft tonyDraft(CreationData data) => CharacterDraft()
  ..name = '冒険者トニー'
  ..gender = '男性'
  ..lifePaths = ['勤勉', 'お淑やか']
  ..birthPlace = 'マーゼランド王国'
  ..chooseRace(data.race('北方人')!)
  ..abilityBase = {...tonyBase}
  ..elementBase = {
    for (final e in creationElements)
      if (e.rolled) e.code: 50,
  }
  ..extraClasses = ['ナイト', 'ソルジャー']
  ..appliedClasses = ['ナイト', 'ソルジャー']
  ..classSkills = ['スラッシュ', 'ブロッキング']
  ..raceSkills = ['ハイランダー', '不屈の胆力']
  ..itemLists = {'精霊石': '素材', '封じられた精霊石': '素材'};

void main() {
  test('クラスのスキルと共通スキルを分け、習得条件を満たすものだけ出す', () {
    final data = creationTestData();
    final draft = tonyDraft(data)
      ..extraClasses = ['ウィザード', '冒険者']
      ..appliedClasses = []
      ..classSkills = [];
    final sheet = CreationSheet(draft, data);

    // 魔術師共通スキルはウィザードのスキルとは別の欄。火50は60に届かないので出さない。闇は0。
    expect(sheet.classSkillChoices.map((c) => c.title), [
      '《一般》のスキル',
      '《ウィザード》のスキル',
      '《冒険者》のスキル',
      '〈魔術師共通スキル〉',
    ]);
    expect(sheet.classSkillChoices[1].skills, ['マナチャージ']);
    expect(sheet.classSkillChoices[3].skills, ['アルクス・ルーキス']);
    // ゆびきり：人間（北方人）で、マナチャージか応急手当を習得していること
    expect(sheet.classSkillChoices[2].skills, isEmpty);
    draft.classSkills = ['マナチャージ'];
    expect(sheet.classSkillChoices[2].skills, ['ゆびきり']);
    draft.classSkills.add('ゆびきり');

    // 条件のスキルを外すと、それを条件にしていたスキルも外れる
    draft.classSkills.remove('マナチャージ');
    expect(sheet.pruneSkills(), isTrue);
    expect(draft.classSkills, isEmpty);

    // 初期所有品：ルールの分と、冒険者の証明書
    expect(sheet.startingItems, const [
      CreationItem('ジルダ金貨', 3),
      CreationItem('精霊石', 20),
      CreationItem('封じられた精霊石', 30),
      CreationItem('冒険者ギルドの証明書-ブロンズ-', 1),
    ]);
  });

  test('ソーサラーは〈ソーサラースキル〉を2つまで、7つの数に入れずに選べる', () {
    final data = creationTestData();
    final draft = tonyDraft(data)
      ..extraClasses = ['ソーサラー']
      ..appliedClasses = []
      ..classSkills = ['応急手当'];
    final sheet = CreationSheet(draft, data);
    final bonus = sheet.bonusSkillChoices.single;
    expect(bonus.className, 'ソーサラー');
    expect(bonus.bonus.count, 2);
    // 魔眼はライフパス《第三の目》が無いと出さない
    expect(bonus.skills, ['グレアバースト', 'テレパシー', '千里眼']);
    expect(sheet.classSkillChoices[1].skills, isEmpty);

    draft.bonusSkills = {
      'ソーサラー': ['グレアバースト', '千里眼'],
    };
    expect(sheet.classSkillCount, 1);
    expect(sheet.skills, containsAll(['応急手当', 'グレアバースト', '千里眼']));
    expect(sheet.checks.firstWhere((c) => c.label == 'スキル').ok, isTrue);

    // ソーサラーをやめると、そのスキルも外れる
    draft.extraClasses = [];
    sheet.pruneSkills();
    expect(draft.bonusSkills, isEmpty);
    expect(sheet.skills, isNot(contains('グレアバースト')));

    // 作りかけの保存と読み込み
    draft.bonusSkills = {
      'ソーサラー': ['テレパシー'],
    };
    final again = CharacterDraft.fromJson(
      jsonDecode(jsonEncode(draft.toJson())) as Map<String, dynamic>,
    );
    expect(again.bonusSkills, {
      'ソーサラー': ['テレパシー'],
    });
  });

  test('ライフパスのスキルは、クラススキルの枠を使って選び、ライフパスを外すと外れる', () {
    final data = creationTestData();
    final draft = tonyDraft(data)
      ..lifePaths = ['聖女']
      ..classSkills = ['応急手当'];
    final sheet = CreationSheet(draft, data);
    final choice = sheet.lifePathSkillChoices.single;
    expect(choice.lifePath, '聖女');
    expect(choice.skills, ['ガーデングレイス', 'マナの天恵']);
    expect(sheet.classSkillCount, 1);

    draft.lifePathSkills = {
      choice.key: ['マナの天恵'],
    };
    expect(sheet.lifePathSkills, ['マナの天恵']);
    // 選ぶとクラススキルの枠を1つ使う
    expect(sheet.classSkillCount, 2);
    expect(sheet.skills, containsAll(['応急手当', 'マナの天恵']));
    expect(sheet.checks.firstWhere((c) => c.label == 'スキル').ok, isTrue);

    // 選べる数を超えると、確認で知らせる
    draft.lifePathSkills = {
      choice.key: ['マナの天恵', 'ガーデングレイス'],
    };
    expect(sheet.checks.firstWhere((c) => c.label == 'スキル').ok, isFalse);

    // 作りかけの保存と読み込み
    final again = CharacterDraft.fromJson(
      jsonDecode(jsonEncode(draft.toJson())) as Map<String, dynamic>,
    );
    expect(again.lifePathSkills, draft.lifePathSkills);

    // ライフパスを外すと、そのスキルも外れる
    draft.lifePaths = ['勤勉'];
    sheet.pruneSkills();
    expect(draft.lifePathSkills, isEmpty);
    expect(sheet.skills, isNot(contains('マナの天恵')));
  });

  test('Bot の一覧を読む', () {
    final data = creationTestData();
    expect(data.races.map((r) => r.name), ['北方人', '人魚']);
    expect(data.race('人魚')!.group, '獣人');
    expect(data.race('北方人')!.bonusSummary, '生命+10% 筋力+10%');
    expect(
      data.race('人魚')!.bonusSummary,
      '精神+20% 魔力+10% 敏捷-10% 火属性-10% 水属性+200%',
    );
    expect(data.classNamed('ナイト')!.stats['生命'], 16);
    expect(data.lifePath('お淑やか')!.bonusSummary, '生命-5 精神+5 魅力+5 敏捷-5 幸運+5');
    expect(data.lifePath('お淑やか')!.restricted, isTrue);
    expect(data.lifePath('勤勉')!.restricted, isFalse);

    // 出身地は前後の空白を除いた名前で探す
    expect(data.birthPlaces.map((b) => b.name), ['マーゼランド王国', 'サンザルデ連邦', '天界']);
    expect(data.birthPlace(' マーゼランド王国 ')!.summary, '経験値と決意を30獲得する。');
    final heaven = data.birthPlace('天界')!;
    expect(heaven.restricted, isTrue);
    expect(heaven.conditions, '自身の種族が《天使》であること');
    expect(data.birthPlace('どこかの村'), isNull);
  });

  test('古いサーバーの一覧（出身地が無い）も読める', () {
    final data = CreationData.fromJson({'races': [], 'lifePaths': []});
    expect(data.birthPlaces, isEmpty);
    expect(data.birthPlace('マーゼランド王国'), isNull);
  });

  test('能力値は（基礎＋成長＋ライフパス＋クラス＋称号）×種族を切り捨てる', () {
    final data = creationTestData();
    final sheet = CreationSheet(tonyDraft(data), data);
    final vit = sheet.abilities.first;
    // 69 + 0 + (-5) + (16+13) + 0 = 93、×1.1 = 102.3 → 102
    expect(vit.life, -5);
    expect(vit.classValue, 29);
    expect(vit.racePercent, 110);
    expect(vit.total, 102);
    expect(vit.statusText, '102((基礎69+成長0+ライフパス-5+クラス29+称号0)×種族1.1)');
    // 種族ボーナスの無い能力値は ×1
    expect(
      sheet.abilities[1].statusText,
      '91((基礎62+成長0+ライフパス5+クラス24+称号0)×種族1)',
    );
    expect(sheet.baseAbilitySum, tonyBase.values.reduce((a, b) => a + b));
  });

  test('リソースは Bot と同じ式（SP・MP は 0.1・0.05 を掛けて切り捨て）', () {
    final data = creationTestData();
    final sheet = CreationSheet(tonyDraft(data), data);
    int t(String name) =>
        sheet.abilities.firstWhere((a) => a.name == name).total;
    expect(sheet.hp, t('生命') * 7 + t('筋力') * 3);
    expect(sheet.san, t('精神') * 7 + t('知力') * 3);
    expect(sheet.sp, ((t('筋力') * 7 + t('敏捷') * 3) / 10).floor());
    expect(sheet.mpBase, ((t('魔力') * 7 + t('精神') * 3) * 5 / 100).floor());
    expect(sheet.mp, sheet.mpBase + 10); // お淑やかの MP最大値+10
  });

  test('属性値は Bot の float の計算と同じ（0.9×50 は 45）', () {
    final data = creationTestData();
    final draft = tonyDraft(data)..chooseRace(data.race('人魚')!);
    final sheet = CreationSheet(draft, data);
    expect(sheet.elements[0].total, 45);
    expect(sheet.elements[0].statusText, '45((基礎50+称号0)×種族0.9)');
    expect(sheet.elements[1].statusText, '150((基礎50+称号0)×種族3)');
    expect(percentText(125), '1.25');
    expect(percentText(100), '1');
  });

  test('種族を選ぶと倍率が入り、種族スキル・特性の選択はやり直しになる', () {
    final data = creationTestData();
    final draft = tonyDraft(data)..chosenTraits = ['霊獣'];
    draft.chooseRace(data.race('人魚')!);
    expect(draft.raceSkills, isEmpty);
    expect(draft.chosenTraits, isEmpty);

    final sheet = CreationSheet(draft, data);
    // 倍率は選んだ種族から自動で決まる（成長・称号は0）
    AbilityLine line(String name) =>
        sheet.abilities.firstWhere((a) => a.name == name);
    expect(line('精神').racePercent, 120);
    expect(line('敏捷').racePercent, 90);
    expect(line('生命').racePercent, 100);
    expect(line('精神').growth, 0);
    expect(line('精神').title, 0);
    expect(sheet.elements[1].racePercent, 300);
    expect(sheet.elements[6].racePercent, 100); // 光
    expect(sheet.raceSkillChoices, ['溺惑の唄', '静謐の唄', 'ワイルドセンス']);
    expect(sheet.fixedTraits, ['水棲']);
    // 獣人共通の特性から、人魚が選べないもの（フロムエタナティア・霊獣）を除く。残りが1つなので自動で習得
    final common = sheet.traitChoices.single;
    expect(common.choices, ['フロムウタレア']);
    expect(sheet.traits, ['水棲', 'フロムウタレア']);
  });

  test('必ず持つ特性と選ぶ特性を分け、決まっている性別を確かめる', () {
    final race = CreationRace.fromJson(const {
      'name': '試しの種族',
      'kinds': ['非生物'],
      'fixedTraits': ['リビングデッド'],
      'traits': ['グリムリーパー', 'リッチ'],
      'traitChoices': 1,
      'settings': ['性別女性固定'],
    });
    expect(race.fixedGender, '女性');
    final data = CreationData(races: [race]);
    final draft = CharacterDraft()..chooseRace(race);
    draft.chosenTraits.add('リッチ');
    final sheet = CreationSheet(draft, data);
    expect(sheet.fixedTraits, ['リビングデッド']);
    expect(sheet.traits, ['リビングデッド', 'リッチ']);
    bool genderOk() => CreationSheet(
      draft,
      data,
    ).checks.firstWhere((c) => c.label == '種族の性別').ok;
    draft.gender = '男性';
    expect(genderOk(), isFalse);
    draft.gender = '女性';
    expect(genderOk(), isTrue);
  });

  test('能力値・属性値はダイスで決め、入れ替えだけできる', () {
    final draft = CharacterDraft();
    expect(draft.abilitiesRolled, isFalse);
    expect(draft.elementsRolled, isFalse);

    // 振った値はいつも 40+2d20（42〜80）と 1d100（1〜100）。光と闇は0
    for (var seed = 0; seed < 200; seed++) {
      draft
        ..rollAbilities(Random(seed))
        ..rollElements(Random(seed));
      expect(draft.abilitiesRolled, isTrue);
      expect(draft.elementsRolled, isTrue);
      for (final v in draft.abilityBase.values) {
        expect(v, inInclusiveRange(baseAbilityRange.min, baseAbilityRange.max));
      }
      for (final e in creationElements) {
        final v = draft.elementBase[e.code]!;
        if (e.rolled) {
          expect(v, inInclusiveRange(1, 100));
        } else {
          expect(v, 0);
        }
      }
    }

    draft.abilityBase = {...tonyBase};
    draft.swapAbilities('vit', 'luk');
    expect(draft.abilityBase['vit'], tonyBase['luk']);
    expect(draft.abilityBase['luk'], tonyBase['vit']);

    draft.elementBase = {'fire': 10, 'water': 90, 'light': 0, 'dark': 0};
    draft.swapElements('fire', 'water');
    expect(draft.elementBase, {'fire': 90, 'water': 10, 'light': 0, 'dark': 0});

    // 保存して読み直しても同じ（古い作りかけの成長・称号・種族%は読まない）
    final json = jsonDecode(jsonEncode(draft.toJson())) as Map<String, dynamic>;
    expect(json.containsKey('abilityGrowth'), isFalse);
    final back = CharacterDraft.fromJson({
      ...json,
      'abilityGrowth': {'vit': 9},
    });
    expect(back.abilityBase, draft.abilityBase);
    final sheet = CreationSheet(back, creationTestData());
    expect(sheet.abilities.first.growth, 0);
  });

  test('確認：作り方と違うところと、登録できないところ', () {
    final data = creationTestData();
    final draft = tonyDraft(data);
    var sheet = CreationSheet(draft, data);
    expect(sheet.checks.where((c) => !c.ok).map((c) => c.label), isEmpty);
    expect(sheet.canRegister, isTrue);

    draft
      ..abilityBase['vit'] = 90
      ..name = '冒険者 トニー';
    sheet = CreationSheet(draft, data);
    expect(sheet.checks.where((c) => !c.ok).map((c) => c.label), [
      '名前',
      '基礎能力値',
    ]);
    expect(sheet.canRegister, isFalse);

    draft
      ..name = 'トニー'
      ..extraClasses = ['ナイト', 'パラディン'];
    sheet = CreationSheet(draft, data);
    expect(sheet.checks.where((c) => !c.ok).map((c) => c.label), [
      '基礎能力値',
      'クラス',
      '設定クラス',
    ]);
    // 設定クラスが習得クラスに無い（ソルジャー）ので、登録できない
    expect(sheet.canRegister, isFalse);

    // 種族スキルは枠いっぱいまで選ぶ（足りないと登録できない）
    final few = tonyDraft(data)..raceSkills = ['ハイランダー'];
    sheet = CreationSheet(few, data);
    expect(sheet.requiredRaceSkills, 2);
    expect(sheet.checks.where((c) => !c.ok).map((c) => c.label), ['種族スキル']);
    expect(sheet.canRegister, isFalse);

    // 精霊石は記録先が決まっている（貴重品）ので、選ばなくてもよい
    final other = tonyDraft(data)..itemLists.remove('精霊石');
    sheet = CreationSheet(other, data);
    expect(sheet.checks.where((c) => !c.ok), isEmpty);
    expect(sheet.canRegister, isTrue);
    expect(sheet.itemList('精霊石'), '貴重品');

    // 記録先の決まっていない初期所有品は、全部のリストを選ぶ（?stg で登録するので、登録できない）
    sheet = CreationSheet(other, creationTestDataWithoutFixedLists());
    expect(sheet.checks.where((c) => !c.ok).map((c) => c.label), ['初期所有品の記録先']);
    expect(sheet.canRegister, isFalse);
  });

  test('ライフパスは2つまで。1つでも、選ばなくても登録できる', () {
    final data = creationTestData();
    for (final (lifePaths, note, line) in [
      (<String>[], 'あと2つ選べます（このままでも登録できます）', '【ライフパス】\n'),
      (['勤勉'], 'あと1つ選べます（このままでも登録できます）', '【ライフパス】勤勉\n'),
      (['勤勉', 'お淑やか'], '', '【ライフパス】勤勉, お淑やか\n'),
    ]) {
      final sheet = CreationSheet(tonyDraft(data)..lifePaths = lifePaths, data);
      expect(sheet.canRegister, isTrue, reason: '$lifePaths');
      final check = sheet.checks.singleWhere((c) => c.label == 'ライフパス');
      expect(check.ok, isTrue);
      expect(check.note, note);
      expect(sheet.statusText, contains(line));
      expect(sheet.request('app-user')['lifePaths'], lifePaths);
    }
    // 多すぎる作りかけは登録できない
    final many = CreationSheet(
      tonyDraft(data)..lifePaths = ['勤勉', 'お淑やか', '楽天家'],
      data,
    );
    expect(many.checks.where((c) => !c.ok).map((c) => c.label), ['ライフパス']);
    expect(many.canRegister, isFalse);
  });

  test('ステータスの文と登録の要求', () {
    final data = creationTestData();
    final sheet = CreationSheet(tonyDraft(data), data);
    final text = sheet.statusText;
    expect(
      text,
      startsWith('●基本\n【名前】冒険者トニー\n【種族】北方人\n【性別】男性\n【ライフパス】勤勉, お淑やか\n'),
    );
    expect(text, contains('【火属性】50((基礎50+称号0)×種族1)\n'));
    expect(text, contains('【光属性】0((基礎0+称号0)×種族1)\n'));
    expect(
      text,
      contains(
        '●習得称号\n女神ウタレアの加護\n●習得クラス\n一般, ナイト, ソルジャー\n●設定クラス\nナイト, ソルジャー\n',
      ),
    );
    expect(
      text,
      contains('●習得特性\n●習得スキル\nスラッシュ, ブロッキング, ハイランダー, 不屈の胆力\n●ディスティニースパイク'),
    );

    final req = sheet.request('app-user');
    expect(req['name'], '冒険者トニー');
    expect(req['classes'], ['一般', 'ナイト', 'ソルジャー']);
    expect(req['titles'], ['女神ウタレアの加護']);
    final vit = (req['abilities'] as Map)['vit'] as Map;
    expect(vit, {
      'base': 69,
      'growth': 0,
      'life': -5,
      'class': 29,
      'title': 0,
      'racePercent': 110,
    });
    expect(((req['elements'] as Map)['dark'] as Map)['base'], 0);
    // 装備の画面の最大値（?set res）と、初期所有品の記録先（ジルダ金貨は所持金、精霊石は貴重品に決まっている）
    expect(req['resourceMax'], {
      'HP': sheet.hp,
      'SP': sheet.sp,
      'SAN': sheet.san,
      'MP': sheet.mp,
    });
    expect(req['items'], [
      {'name': 'ジルダ金貨', 'count': 3, 'list': '所持金'},
      {'name': '精霊石', 'count': 20, 'list': '貴重品'},
      {'name': '封じられた精霊石', 'count': 30, 'list': '貴重品'},
    ]);
    expect(req.containsKey('iconUrl'), isFalse);
    expect(sheet.startingZilda, 432);
    // ジルダ金貨は所持金に決まっている（作りかけに別のリストが残っていても所持金）
    final draft = tonyDraft(data)..itemLists['ジルダ金貨'] = '貴重品';
    expect(CreationSheet(draft, data).startingZilda, 432);
    // 記録先の決まっていない硬貨は、リストにも入れられる。選んだリストは作りかけに残る
    expect(
      CreationSheet(draft, creationTestDataWithoutFixedLists()).startingZilda,
      0,
    );
    expect(
      CharacterDraft.fromJson(
        jsonDecode(jsonEncode(draft.toJson())) as Map<String, dynamic>,
      ).itemLists['ジルダ金貨'],
      '貴重品',
    );
  });

  test('ライフパスと出身地の効果を、経験値・決意・リソースの最大値・スキルに反映する', () {
    final data = creationTestData();
    expect(data.lifePath('お淑やか')!.applied.summary, ['MP最大値+10']);
    expect(data.lifePath('楽天家')!.applied.summary, ['SAN最大値×1.1']);
    expect(data.birthPlace('マーゼランド王国')!.applied.summary, ['経験値と決意+30']);
    expect(data.birthPlace('サンザルデ連邦')!.applied.summary, ['経験値+30']);

    // トニー（お淑やか・マーゼランド王国）：MP最大値+10、経験値と決意+30
    final tony = CreationSheet(tonyDraft(data), data);
    expect((tony.mpBase, tony.mp), (39, 49));
    expect((tony.exp, tony.det), (30, 30));
    final text = tony.statusText;
    expect(text, contains('【HP最大値】1044(1044×1+0)\n'));
    expect(text, contains('【MP最大値】49(39×1+10)\n'));
    expect(text, contains('【経験値】30\n【決意】30\n'));
    final req = tony.request('app-user');
    expect((req['exp'], req['det']), (30, 30));
    expect(req['resourceAdds'], {'MP': 10});
    expect(req['resourceRates'], <String, double>{});

    // 楽天家：SAN最大値×1.1（Bot の float の計算：832×1.1 = 915）。サンザルデ連邦：経験値+30 と南ロリア語
    final draft = tonyDraft(data)
      ..lifePaths = ['お淑やか', '楽天家']
      ..birthPlace = 'サンザルデ連邦';
    final sheet = CreationSheet(draft, data);
    expect((sheet.sanBase, sheet.san), (832, 915));
    expect(sheet.statusText, contains('【SAN最大値】915(832×1.1+0)\n'));
    expect((sheet.exp, sheet.det), (30, 0));
    expect(sheet.skills, contains('南ロリア語'));
    expect(sheet.request('app-user')['resourceRates'], {'SAN': 1.1});

    // 言語は外せる（外したものは作りかけに残る）
    draft.declinedFreeSkills = ['南ロリア語'];
    expect(CreationSheet(draft, data).skills, isNot(contains('南ロリア語')));
    expect(CharacterDraft.fromJson(draft.toJson()).declinedFreeSkills, [
      '南ロリア語',
    ]);

    // 一覧に無い出身地を手で書いたときは、効果なし
    draft.birthPlace = 'どこかの村';
    expect(
      (CreationSheet(draft, data).exp, CreationSheet(draft, data).det),
      (0, 0),
    );
  });

  test('作りかけは JSON にして戻せる', () {
    final data = creationTestData();
    final draft = tonyDraft(data)..goddessTitle = false;
    final back = CharacterDraft.fromJson(draft.toJson());
    expect(back.toJson(), draft.toJson());
    expect(
      CreationSheet(back, data).statusText,
      CreationSheet(draft, data).statusText,
    );
  });
}
