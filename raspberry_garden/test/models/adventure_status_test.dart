import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/api/adventure_api.dart';
import 'package:raspberry_garden/models/adventure_status.dart';
import 'package:raspberry_garden/models/battle_status.dart';

void main() {
  test('修理は施設のまとまりに出し、施設のボタンから選べる', () {
    const choices = [
      BattleChoice(value: '1', label: '修理・鍛冶屋・鉄の剣（18ジルダ）'),
      BattleChoice(value: '2', label: '修理・鍛冶屋・古い弓（18ジルダ）'),
    ];
    final group = groupAdventureChoices(choices).single;
    expect((group.kind, group.title), (AdventureChoiceKind.shop, '鍛冶屋'));
    expect([for (final c in group.choices) c.title], ['鉄の剣を修理', '古い弓を修理']);

    final found = choicesForFacility(
      choices,
      facility: '鍛冶屋',
      action: '修理',
      area: 'アメフィス',
    );
    expect(
      [for (final c in found) (c.value, c.title, c.price)],
      [('1', '鉄の剣', 18), ('2', '古い弓', 18)],
    );
    expect(const AdventureFacility(name: '鍛冶屋').declares('修理'), isTrue);
  });

  test('クエストの放棄は、名前に「・」があっても1つのまとまりに出す', () {
    final group = groupAdventureChoices(const [
      BattleChoice(value: '1', label: 'クエスト放棄・夢・見る人'),
    ]).single;
    expect((group.kind, group.title), (AdventureChoiceKind.quest, 'クエスト放棄'));
    expect(group.choices.single.title, '夢・見る人');
  });

  test('クエストの特別報酬は、達成したクエストのものだけを選べる', () {
    const choices = AdventureChoices(
      choices: [
        AdventureDeclaration(
          label: 'クエスト報酬・夢・見る人・《堕落の種》×1獲得',
          service: 'questClaim',
          quest: '夢・見る人',
        ),
        AdventureDeclaration(
          label: 'クエスト報酬・夢・何もなし。',
          service: 'questClaim',
          quest: '夢',
        ),
        AdventureDeclaration(
          label: 'クエスト納品・夢',
          service: 'questDeliver',
          quest: '夢',
        ),
      ],
    );
    expect(
      [for (final c in choices.rewardsOf('夢・見る人')) (c.value, c.title)],
      [('クエスト報酬・夢・見る人・《堕落の種》×1獲得', '《堕落の種》×1獲得')],
    );
    expect(choices.rewardsOf('夢').single.title, '何もなし。');
    expect(choices.rewardsOf('別の依頼'), isEmpty);
  });

  test('クエストの納品と特別報酬は、まとまりを分けて出す', () {
    const choices = [
      BattleChoice(value: '1', label: 'クエスト納品・夢・見る人'),
      BattleChoice(value: '2', label: 'クエスト報酬・夢・見る人・《堕落の種》×1獲得'),
      BattleChoice(value: '3', label: 'クエスト報酬・別の依頼・何もなし。'),
      BattleChoice(value: '4', label: 'クエスト達成・退治 ×2'),
    ];
    expect(
      [for (final g in groupAdventureChoices(choices)) (g.kind, g.title)],
      [
        (AdventureChoiceKind.quest, 'クエスト納品'),
        (AdventureChoiceKind.quest, 'クエスト報酬'),
        (AdventureChoiceKind.quest, 'クエスト達成'),
      ],
    );
    expect(
      blockedQuests(const {
        'クエスト納品・夢・見る人': '足りません',
        '購入・市場・薬': '料金',
        'クエスト達成・退治': 'まだ',
      }),
      [
        (label: 'クエスト納品・夢・見る人', name: '夢・見る人', reason: '足りません'),
        (label: 'クエスト達成・退治', name: '退治', reason: 'まだ'),
      ],
    );
  });

  test('施設ごとに名前の違う行動も、Bot が送る中身の種類で宣言できる', () {
    final facility = AdventureFacility.fromJson({
      'name': '癒術師の家',
      'actions': ['ヒーリング', 'お祈り', '船旅'],
      'details': [
        {'name': 'ヒーリング', 'kind': 'recovery'},
        {'name': 'お祈り', 'kind': ''},
        {'name': '船旅', 'kind': 'travel'},
      ],
    });
    expect(facility.declares('ヒーリング'), isTrue);
    expect(facility.declares('お祈り'), isFalse);
    expect(facility.declares('船旅'), isFalse);
    expect(facility.travels('船旅'), isTrue);

    const choices = [
      BattleChoice(value: '1', label: 'ヒーリング・癒術師の家（12フィファナ）'),
      BattleChoice(value: '2', label: 'お納め・授与所・清め塩×1（1穂銭）'),
      BattleChoice(value: '3', label: '治療・八つ目の呪術師（《蜘蛛の目》×1）'),
    ];
    AdventureChoice find(String facility, String action) => choicesForFacility(
      choices,
      facility: facility,
      action: action,
      area: 'ヘーナの森村',
    ).single;
    final healing = find('癒術師の家', 'ヒーリング');
    expect(
      (healing.value, healing.title, healing.price, healing.unit),
      ('1', '癒術師の家でヒーリングを受ける', 12, 'フィファナ'),
    );
    expect(find('授与所', 'お納め').title, '清め塩×1');
    final paid = find('八つ目の呪術師', '治療');
    expect((paid.price, paid.unit), (1, '個の《蜘蛛の目》'));

    final group = groupAdventureChoices([choices.first]).single;
    expect((group.kind, group.title), (AdventureChoiceKind.shop, '癒術師の家'));
    expect(group.choices.single.title, 'ヒーリング');
    expect(
      BattlePrompt.declarationHeading('ミナ：ヒーリング・癒術師の家（12フィファナ）\n…'),
      '行動を宣言します',
    );
  });

  test('ボス戦は進行のまとまりに「ボスと戦う」で出す', () {
    const choices = [
      BattleChoice(value: '7', label: '進行・エンカウント'),
      BattleChoice(value: '8', label: 'ボス戦・コリンダンジョン-第2層-'),
    ];
    final group = groupAdventureChoices(choices).single;
    expect((group.kind, group.title), (AdventureChoiceKind.progress, '進行'));
    expect(
      [for (final c in group.choices) c.title],
      ['エンカウント', 'ボスと戦う（コリンダンジョン-第2層-）'],
    );
    expect(BattlePrompt.declarationHeading('ミナ：ボス戦・コリンダンジョン-第2層-'), '行動を宣言します');
  });

  test('進行ロールを達成したら、振れない理由と「もう一度探索する」を進行のまとまりに出す', () {
    const reason = '進行ロールは達成済みです。';
    const again = [BattleChoice(value: '3', label: '移動しなおす・セーム平原')];
    final group = groupAdventureChoices(again).single;
    expect((group.kind, group.title), (AdventureChoiceKind.progress, '進行'));
    expect(group.choices.single.title, 'もう一度探索する（セーム平原へ移動しなおす）');

    const unavailable = {'購入・市場・タイ×1': '足りません', '進行・エンカウント': '$reason '};
    expect(progressBlockedReason(again, unavailable), reason);
    // ほかの進み方なら振れる・進行ロールが無いエリアでは、何も出さない
    expect(
      progressBlockedReason(const [
        BattleChoice(value: '1', label: '進行・水上エンカウント'),
      ], unavailable),
      '',
    );
    expect(progressBlockedReason(again, const {'購入・市場・タイ×1': '足りません'}), '');

    // 進行ロールが条件の行動も、達成したあとは届いた理由（回数など）を見せる
    const detail = '【宣言条件】進行ロール達成後';
    expect(facilityBlockedReason(detail), contains('進行ロールを達成すると'));
    expect(
      facilityBlockedReason(detail, unavailable: '今日の採取は5回まで行いました。'),
      '今日の採取は5回まで行いました。',
    );
  });

  test('治療は施設のまとまりに出し、施設のボタンから選べる', () {
    const choices = [BattleChoice(value: '3', label: '治療・聖堂（6ジルダ）')];
    final group = groupAdventureChoices(choices).single;
    expect((group.kind, group.title), (AdventureChoiceKind.shop, '聖堂'));
    expect(group.choices.single.title, '治療を受ける');

    final found = choicesForFacility(
      choices,
      facility: '聖堂',
      action: '治療',
      area: 'アメフィス',
    ).single;
    expect((found.value, found.title, found.price), ('3', '聖堂で治療を受ける', 6));
  });

  test('食事は施設のまとまりに出し、施設のボタンから選べる', () {
    const choices = [BattleChoice(value: '5', label: '食事・酒場宿・サンザルデ風ランチ')];
    final group = groupAdventureChoices(choices).single;
    expect((group.kind, group.title), (AdventureChoiceKind.shop, '酒場宿'));
    expect(group.choices.single.title, 'サンザルデ風ランチを食べる');

    final found = choicesForFacility(
      choices,
      facility: '酒場宿',
      action: '食事',
      area: 'サウスオーバス',
    ).single;
    expect((found.value, found.title, found.price), ('5', 'サンザルデ風ランチ', null));
    expect(const AdventureFacility(name: '酒場宿').declares('食事'), isTrue);
  });

  test('特殊行動は採取と同じ並びにまとめ、エリア全体のボタンから選べる', () {
    const choices = [BattleChoice(value: '4', label: '特殊行動・まだ温かい遺体')];
    final group = groupAdventureChoices(choices).single;
    expect((group.kind, group.title), (AdventureChoiceKind.gathering, '特殊行動'));
    expect(group.choices.single.title, 'まだ温かい遺体');

    final found = choicesForFacility(
      choices,
      facility: 'ジョーロンの森',
      action: '特殊行動',
      area: 'ジョーロンの森',
    ).single;
    expect((found.value, found.title), ('4', 'まだ温かい遺体'));
  });

  test('移動は種類「移動」にまとめ、施設と行き先から宣言の手段を見つける', () {
    const choices = [
      BattleChoice(value: '1', label: '移動・港・ルケルケ島（8ジルダ）'),
      BattleChoice(value: '2', label: '移動・サブロスク・セーム平原'),
    ];
    final group = groupAdventureChoices(choices).single;
    expect(group.kind, AdventureChoiceKind.travel);
    expect(
      [for (final c in group.choices) c.title],
      ['ルケルケ島へ（港）', 'セーム平原へ（サブロスク）'],
    );
    expect(group.choices.first.price, 8);

    final found = travelChoiceFor(
      choices,
      facility: '港',
      destination: 'ルケルケ島',
    )!;
    expect((found.value, found.price), ('1', 8));
    expect(
      travelChoiceFor(choices, facility: 'サブロスク', destination: 'セーム平原')!.value,
      '2',
    );
    expect(
      travelChoiceFor(choices, facility: '港', destination: 'セーム平原'),
      isNull,
    );
  });

  test('施設からの移動の行き先を、宣言の一覧から集める（施設名の無い区画はエリアの名前で届く）', () {
    const choices = [
      BattleChoice(value: '1', label: '移動・港・ルケルケ島（8ジルダ）'),
      BattleChoice(value: '2', label: '移動・サウスオーバス・セーム平原'),
      BattleChoice(value: '3', label: '移動・サウスオーバス・北の森'),
      BattleChoice(value: '4', label: '宿泊・酒場宿（6ジルダ）'),
    ];
    final port = travelDestinationsFor(
      choices,
      facility: '港',
      area: 'サウスオーバス',
      known: ['セーム平原'],
    );
    expect(
      [for (final d in port) (d.name, d.fare)],
      [('ルケルケ島', '8ジルダ'), ('セーム平原', '')],
    );
    final whole = travelDestinationsFor(
      choices,
      facility: 'サウスオーバス',
      area: 'サウスオーバス',
    );
    expect([for (final d in whole) d.name], ['セーム平原', '北の森']);
    expect(
      travelChoiceFor(
        choices,
        facility: '港',
        destination: 'セーム平原',
        area: 'サウスオーバス',
      )!.value,
      '2',
    );
    expect(isTravelAction('行き先（馬車）'), isTrue);
    expect(isTravelAction('帰り道'), isTrue);
    expect(isTravelAction('行先'), isTrue);
    expect(isTravelAction('宿泊'), isFalse);
  });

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

  test('宣言の案内を出すチャンネルを読む', () {
    final status = AdventureStatus.fromJson({
      'name': 'ゾルファ',
      'area': {'name': 'アルゼーペン'},
      'channel': 'アルゼーペン',
      'areaChannel': true,
    });
    expect(status.channel, 'アルゼーペン');
    expect(status.areaChannel, isTrue);
    final fallback = AdventureStatus.fromJson({'name': 'ゾルファ'});
    expect(fallback.channel, '');
    expect(fallback.areaChannel, isFalse);
  });

  test('施設の行動（宿泊・購入・採取）に当たる手段を選ぶ', () {
    const choices = [
      BattleChoice(value: '1', label: '宿泊・酒場宿（50ジルダ）'),
      BattleChoice(value: '2', label: '購入・市場・ポーション×1（20ジルダ）'),
      BattleChoice(value: '3', label: '購入・道具屋・ロープ×1（5ジルダ）'),
      BattleChoice(value: '4', label: '購入・市場・薬草×3（12ジルダ）'),
      BattleChoice(value: '5', label: '採取・果樹園・りんご'),
      BattleChoice(value: '6', label: '採取・浜辺の貝殻'),
      BattleChoice(value: '7', label: '《ヒール》'),
    ];
    const facilities = ['アルゼーペン', '酒場宿', '市場', '道具屋', '果樹園'];
    List<AdventureChoice> pick(String facility, String action) =>
        choicesForFacility(
          choices,
          facility: facility,
          action: action,
          area: 'アルゼーペン',
          facilities: facilities,
        );

    final inn = pick('酒場宿', '宿泊');
    expect(inn.single.value, '1');
    expect(inn.single.title, '酒場宿に泊まる');
    expect(inn.single.price, 50);

    final market = pick('市場', '購入');
    expect([for (final c in market) c.value], ['2', '4']);
    expect([for (final c in market) c.title], ['ポーション×1', '薬草×3']);
    expect(market.last.price, 12);

    expect(pick('果樹園', '採取').single.title, 'りんご');
    // エリア全体の採取は、施設の名前が付かない
    expect(pick('アルゼーペン', '採取').single.title, '浜辺の貝殻');
    expect(pick('酒場宿', '購入'), isEmpty);
  });

  test('一覧に無い施設の行動は、Bot が送った理由（いちばん安いもの）を見せる', () {
    const unavailable = {
      '購入・市場・タイ×1（12ジルダ）': 'ジルダが足りません（12ジルダ必要・所持金0ジルダ）。',
      '購入・市場・トマト×1（1ジルダ）': 'ジルダが足りません（1ジルダ必要・所持金0ジルダ）。',
      '宿泊・酒場宿（6ジルダ）': 'ジルダが足りません（6ジルダ必要・所持金0ジルダ）。',
      '移動・馬車・王都マーセリード（24ジルダ）': 'ジルダが足りません（24ジルダ必要・所持金0ジルダ）。',
    };
    String? reason(String facility, String action) =>
        unavailableReasonForFacility(
          unavailable,
          facility: facility,
          action: action,
          area: 'アルゼーペン',
          facilities: const ['市場', '酒場宿', '馬車'],
        );
    expect(
      reason('市場', '購入'),
      'いちばん安い「トマト×1」も宣言できません。ジルダが足りません（1ジルダ必要・所持金0ジルダ）。',
    );
    expect(reason('酒場宿', '宿泊'), 'ジルダが足りません（6ジルダ必要・所持金0ジルダ）。');
    expect(reason('鍛冶屋', '購入'), isNull);
    expect(
      facilityBlockedReason('', unavailable: reason('酒場宿', '宿泊')),
      'ジルダが足りません（6ジルダ必要・所持金0ジルダ）。',
    );
    expect(
      unavailableTravelReason(
        unavailable,
        facility: '馬車',
        destination: '王都マーセリード',
      ),
      'ジルダが足りません（24ジルダ必要・所持金0ジルダ）。',
    );
  });

  test('どの通貨やアイテムの料金も読み、どちらかで払える行き先は払い方ごとに出す', () {
    BattleChoice c(String label) => BattleChoice(value: label, label: label);
    final dishes = choicesForFacility(
      [c('食事・青空喫茶・澄水（1フィファナ）'), c('食事・青空喫茶・サンド（2金貨）')],
      facility: '青空喫茶',
      action: '食事',
      area: 'ヒエルヘルタ果園',
    );
    expect(
      [for (final d in dishes) (d.title, d.price, d.unit)],
      [('澄水', 1, 'フィファナ'), ('サンド', 2, '金貨')],
    );
    final ports = travelDestinationsFor(
      [c('移動・港・ルケルケ島（36ジルダ）'), c('移動・港・ルケルケ島（24フィファナ）')],
      facility: '港',
      area: 'アナザーウェールズ',
    );
    expect(
      [for (final d in ports) (d.name, d.fare, d.value)],
      [
        ('ルケルケ島', '36ジルダ', '移動・港・ルケルケ島（36ジルダ）'),
        ('ルケルケ島', '24フィファナ', '移動・港・ルケルケ島（24フィファナ）'),
      ],
    );
    expect(BattlePrompt.declarationHeading('ミナ：お納め・授与所（2金貨）\n…'), '行動を宣言します');
    // 「3ターン」のような数え方は料金ではない
    expect(BattlePrompt.declarationHeading('ミナ：構え・剣（3ターン）\n…'), 'スキルを宣言します');
  });

  test('フィファナの料金も読み、通貨を見せる', () {
    const choices = [
      BattleChoice(value: '購入・市場・リンゴ×1（2フィファナ）', label: '購入・市場・リンゴ×1（2フィファナ）'),
    ];
    final apple = choicesForFacility(
      choices,
      facility: '市場',
      action: '購入',
      area: 'ヒエルヘルタ果園',
    ).single;
    expect((apple.title, apple.price, apple.unit), ('リンゴ×1', 2, 'フィファナ'));
  });

  test('莱銭・穂銭の料金も読み、通貨を見せる（移動の運賃も）', () {
    const choices = [
      BattleChoice(value: '1', label: '購入・市場・大豆×2（1莱銭）'),
      BattleChoice(value: '2', label: '移動・渡し舟・俵大町（4穂銭）'),
    ];
    final soy = choicesForFacility(
      choices,
      facility: '市場',
      action: '購入',
      area: '洛殷',
    ).single;
    expect((soy.title, soy.price, soy.unit), ('大豆×2', 1, '莱銭'));
    final ferry = travelDestinationsFor(
      choices,
      facility: '渡し舟',
      area: '惣谷町',
    ).single;
    expect((ferry.name, ferry.fare), ('俵大町', '4穂銭'));
  });

  test('購入は「購入します」、施設の行動は「行動を宣言します」、ほかは「スキルを宣言します」と見出す', () {
    expect(BattlePrompt.declarationHeading('ゾルファ：購入・ポーション×1\n…'), '購入します');
    expect(BattlePrompt.declarationHeading('ゾルファ：宿泊・宿屋'), '行動を宣言します');
    expect(BattlePrompt.declarationHeading('ゾルファ：リファインドスラッシュ'), 'スキルを宣言します');
    expect(BattlePrompt.declarationHeading('ゾルファ：クエスト納品・良依頼'), '行動を宣言します');
    expect(BattlePrompt.declarationHeading('ゾルファ：クエスト達成・退治'), '行動を宣言します');
    // 名前で見分けられない行動も、エリアの行動と分かっていればスキルとは呼ばない
    expect(
      BattlePrompt.declarationHeading('ゾルファ：掲示板・村・良依頼', area: true),
      '行動を宣言します',
    );
    expect(
      BattlePrompt.declarationHeading('ゾルファ：購入・ポーション×1', area: true),
      '購入します',
    );
  });

  test('交換は、その施設のまとまりに出し、渡すアイテムと見出しを分ける', () {
    const choices = [
      BattleChoice(value: '1', label: '交換・港・ジルダ銅貨×2（《フィファナ霊貨》×3）'),
      BattleChoice(value: '2', label: '交換・港・フィファナ霊貨×3（2ジルダ）'),
    ];
    final group = groupAdventureChoices(choices).single;
    expect((group.kind, group.title), (AdventureChoiceKind.shop, '港'));
    expect(
      [for (final c in group.choices) (c.title, c.price, c.paysItem)],
      [('ジルダ銅貨×2に交換', 3, true), ('フィファナ霊貨×3に交換', 2, false)],
    );
    expect(isExchangeLabel(choices.first.label), isTrue);
    expect(isExchangeLabel('購入・交換所・ポーション×1（2ジルダ）'), isFalse);
    expect(BattlePrompt.declarationHeading('ゾルファ：交換・港・タイ×1'), '交換します');
  });

  test('交換のレートは、同じ理由のものをまとめて出す', () {
    const elf = ExchangeRate(row: '《銅》×2：《霊貨》×3', basis: '【宣言条件】〈魔法生物〉');
    const other = ExchangeRate(row: '《卵》×3：《草》×1', basis: '【宣言条件】なし');
    const more = ExchangeRate(row: '《茸》×2：《綿》×1', basis: '【宣言条件】なし');
    expect(ExchangeRate.describe(const []), '');
    expect(
      ExchangeRate.describe(const [elf, elf]),
      '【適用レート】\n《銅》×2：《霊貨》×3\n【宣言条件】〈魔法生物〉',
    );
    expect(
      ExchangeRate.describe(const [elf, other, more, other]),
      '【適用レート】\n《銅》×2：《霊貨》×3\n【宣言条件】〈魔法生物〉\n\n'
      '【適用レート】\n《卵》×3：《草》×1\n《茸》×2：《綿》×1\n【宣言条件】なし',
    );
    expect(ExchangeRate.fromJson(null), isNull);
  });

  test('購入の宣言かを名前で見分け、1回に買える数を読み、品の名前から ×N を外す', () {
    expect(isPurchaseLabel('購入・ポーション×1'), isTrue);
    expect(isPurchaseLabel('宿泊・宿屋'), isFalse);
    expect(purchasePack('購入・共通商店：道具屋・土×4（1ジルダ）'), 4);
    expect(purchasePack('購入・市場・トマト×1（1ジルダ）'), 1);
    expect(purchasePack('購入・港・卵×2（《フィファナ霊貨》×18）'), 2);
    expect(purchasePack('購入・市場・トマト'), 1);
    expect(purchaseItemName('ポーション×3'), 'ポーション');
  });

  test('移動できない理由：Bot の理由を先に、無ければ移動条件（進行ロール・ボス）から作る', () {
    expect(
      travelBlockedReason('移動条件：進行ロール達成後\nルケルケ島'),
      contains('進行ロールをすべて終えると移動できます'),
    );
    expect(travelBlockedReason('移動条件：ボス討伐後'), contains('ボスを討伐すると'));
    expect(travelBlockedReason('移動条件：ボスエンカウント後'), contains('ボスと遭遇すると'));
    expect(
      travelBlockedReason('移動条件：進行ロール達成後', unavailable: 'ジルダが足りません。'),
      'ジルダが足りません。',
    );
    expect(travelBlockedReason(''), contains('移動の条件を満たしていない'));
  });

  test('同じ返事から作った状態は同じと見分け、内容が変われば違うと見分ける', () {
    Map<String, dynamic> json(String area) => {
      'name': 'トニー',
      'area': {'name': area},
      'battle': false,
    };
    final a = AdventureStatus.fromJson(json('ラズベリア'));
    expect(AdventureStatus.fromJson(json('ラズベリア')).sameAs(a), isTrue);
    expect(AdventureStatus.fromJson(json('ザクロの森')).sameAs(a), isFalse);
    expect(a.sameAs(null), isFalse);
    // 返事から作っていないもの（署名が空）は、いつも違う扱いにして描き直す
    const plain = AdventureStatus(
      name: 'トニー',
      area: AdventureArea(name: 'ラズベリア'),
    );
    expect(plain.sameAs(plain), isFalse);
  });
}
