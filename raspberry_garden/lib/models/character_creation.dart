/// キャラクター作成の画面で使うデータと計算。
/// 計算は Bot のステータス表示（?show sta）と同じにする（能力値は切り捨て、属性値・SP・MP は Bot と同じ float の計算）。
library;

import 'dart:math';
import 'dart:typed_data';

/// 能力値（Bot の列の名前と、表示の名前）。
const creationAbilities = [
  (code: 'vit', name: '生命'),
  (code: 'pow', name: '精神'),
  (code: 'str', name: '筋力'),
  (code: 'int', name: '知力'),
  (code: 'mag', name: '魔力'),
  (code: 'dex', name: '器用'),
  (code: 'agi', name: '敏捷'),
  (code: 'sns', name: '感知'),
  (code: 'app', name: '魅力'),
  (code: 'luk', name: '幸運'),
];

/// 属性値。光と闇は作成のときのダイスロールでは決めない（初めは0）。
const creationElements = [
  (code: 'fire', name: '火', rolled: true),
  (code: 'water', name: '水', rolled: true),
  (code: 'wind', name: '風', rolled: true),
  (code: 'electric', name: '電', rolled: true),
  (code: 'cold', name: '冷', rolled: true),
  (code: 'soil', name: '土', rolled: true),
  (code: 'light', name: '光', rolled: false),
  (code: 'dark', name: '闇', rolled: false),
];

/// 性別の候補（ルール：基本は5種類、自由に書いてもよい）。
const creationGenders = ['男性', '女性', '中性', '無性', '不明'];

/// 作成のときに習得する称号。
const creationTitle = '女神ウタレアの加護';

/// 必ず習得するクラス。
const generalClass = '一般';

/// 作成のときの上限（ルール：キャラクター作成）。
const creationMaxLifePaths = 2;

/// 硬貨の記録先に選べる「所持金」（?coin で記録する）。
const creationWalletChoice = '所持金';

/// 記録先が決まっている初期所有品（選ばなくても、この記録先に入れる）。サーバーが送らないときに使う。
const creationFixedItemLists = {
  'ジルダ金貨': creationWalletChoice,
  '精霊石': '貴重品',
  '封じられた精霊石': '貴重品',
  '冒険者ギルドの証明書-ブロンズ-': '貴重品',
};
const creationMaxRaceSkills = 3;

/// パスワードの長さ（Bot と同じ）。
const creationPasswordMin = 4;
const creationPasswordMax = 64;

/// パスワードとして使えない理由（使えるなら null）。
String? creationPasswordProblem(String password) {
  if (password.isEmpty) return 'パスワードを入力してください。';
  if (password.length < creationPasswordMin ||
      password.length > creationPasswordMax) {
    return 'パスワードは$creationPasswordMin〜$creationPasswordMax文字にしてください。';
  }
  if (password.contains(RegExp(r'\s'))) return 'パスワードに空白は使えません。';
  return null;
}

const creationMaxClassSkills = 7;
const creationMaxExtraClasses = 2;
const creationMaxAppliedClasses = 3;

/// レベルごとの設定クラスの合計ランク（作成のときはレベル1）。
int classRankLimit(int level) => level <= 3
    ? 3
    : level <= 6
    ? 4
    : level <= 9
    ? 5
    : 6;

/// 基礎能力値のダイス（40+2d20）と基礎属性値のダイス（1d100）の範囲。
const baseAbilityRange = (min: 42, max: 80);
const baseElementRange = (min: 1, max: 100);

Map<String, int> _bonuses(Object? json) {
  if (json is! Map) return const {};
  return {
    for (final e in json.entries)
      if (e.value is num) e.key.toString(): (e.value as num).toInt(),
  };
}

List<String> _strings(Object? json) =>
    json is List ? [for (final x in json) x.toString()] : const [];

class CreationRace {
  const CreationRace({
    required this.name,
    this.kinds = const [],
    this.ability = const {},
    this.element = const {},
    this.skills = const [],
    this.traits = const [],
    this.traitChoices = 0,
    this.prohibited = const [],
    this.restricted = false,
    this.unselectable = false,
    this.fixedTraits = const [],
    this.settings = const [],
  });

  factory CreationRace.fromJson(Map<String, dynamic> json) => CreationRace(
    name: json['name']?.toString() ?? '',
    kinds: _strings(json['kinds']),
    ability: _bonuses(json['ability']),
    element: _bonuses(json['element']),
    skills: _strings(json['skills']),
    traits: _strings(json['traits']),
    traitChoices: (json['traitChoices'] as num?)?.toInt() ?? 0,
    prohibited: _strings(json['prohibited']),
    restricted: json['restricted'] == true,
    unselectable: json['unselectable'] == true,
    fixedTraits: _strings(json['fixedTraits']),
    settings: _strings(json['settings']),
  );

  final String name;

  /// 人間・獣人・魔法生物など（「種族」は除く）。
  final List<String> kinds;

  /// 能力値のボーナス（%）。
  final Map<String, int> ability;

  /// 属性値のボーナス（%）。
  final Map<String, int> element;
  final List<String> skills;
  final List<String> traits;

  /// traits から必ず選ぶ数（0 なら全部を習得する）。
  final int traitChoices;

  /// 選べない特性（共通の種族の特性のうち、この種族では選べないもの）。
  final List<String> prohibited;

  /// 習得条件のある種族。
  final bool restricted;

  /// 「通常選択不可」と書かれている種族（一覧で選べない）。
  final bool unselectable;

  /// traits から選ぶ分とは別に、必ず習得する特性。
  final List<String> fixedTraits;

  /// 設定の制限（「性別女性固定」など）。
  final List<String> settings;

  /// 設定の制限で決まっている性別（無ければ null）。
  String? get fixedGender {
    for (final s in settings) {
      final m = RegExp(r'^性別(.+)固定$').firstMatch(s);
      if (m != null) return m.group(1);
    }
    return null;
  }

  /// 一覧の分け方（人間・獣人・魔法生物・精神体・非生物・神族・その他）。
  String get group {
    for (final k in const ['人間', '獣人', '魔法生物', '精神体', '非生物', '神族']) {
      if (kinds.contains(k)) return k;
    }
    return 'その他';
  }

  /// 「生命+10% 筋力+10%」のような短い説明。
  String get bonusSummary {
    String part(Map<String, int> m, String suffix) => [
      for (final e in m.entries)
        '${e.key}$suffix${e.value >= 0 ? '+' : ''}${e.value}%',
    ].join(' ');
    return [
      part(ability, ''),
      part(element, '属性'),
    ].where((s) => s.isNotEmpty).join(' ');
  }
}

List<T> _list<T>(Object? json, T Function(Map<String, dynamic>) read) => [
  for (final x in json is List ? json : const [])
    if (x is Map<String, dynamic>) read(x),
];

/// アイテムと個数。
class CreationItem {
  const CreationItem(this.name, this.count);

  factory CreationItem.fromJson(Map<String, dynamic> json) => CreationItem(
    json['name']?.toString() ?? '',
    (json['count'] as num?)?.toInt() ?? 1,
  );

  final String name;
  final int count;

  @override
  bool operator ==(Object other) =>
      other is CreationItem && other.name == name && other.count == count;

  @override
  int get hashCode => Object.hash(name, count);

  @override
  String toString() => '《$name》×$count';
}

/// クラス習得時に〈category〉から count 個まで選んで習得できるスキル（ソーサラー）。
/// outsideLimit ならクラススキル7個の制限に入らない。
class CreationBonusSkills {
  const CreationBonusSkills({
    required this.category,
    this.count = 0,
    this.outsideLimit = false,
    this.skills = const [],
  });

  factory CreationBonusSkills.fromJson(Map<String, dynamic> json) =>
      CreationBonusSkills(
        category: json['category']?.toString() ?? '',
        count: (json['count'] as num?)?.toInt() ?? 0,
        outsideLimit: json['outsideLimit'] == true,
        skills: _strings(json['skills']),
      );

  final String category;
  final int count;
  final bool outsideLimit;
  final List<String> skills;
}

/// ライフパスで習得するスキル。「キャラ作成時に選べるクラススキル枠を [slots] つ消費して」、
/// [skills] から [choose] つ選んで習得する（《剣豪の弟子》の《リファインドスラッシュ》、《聖女》の3つから1つなど）。
class CreationSkillChoice {
  const CreationSkillChoice({
    this.slots = 1,
    this.choose = 1,
    this.skills = const [],
  });

  factory CreationSkillChoice.fromJson(Map<String, dynamic> json) =>
      CreationSkillChoice(
        slots: (json['slots'] as num?)?.toInt() ?? 1,
        choose: (json['choose'] as num?)?.toInt() ?? 1,
        skills: _strings(json['skills']),
      );

  final int slots;
  final int choose;
  final List<String> skills;
}

/// 共通スキルの欄（〈魔術師共通スキル〉など）。この欄を持つクラスを習得していると選べる。
class CreationSkillGroup {
  const CreationSkillGroup({
    required this.name,
    this.kind = '',
    this.skills = const [],
  });

  factory CreationSkillGroup.fromJson(Map<String, dynamic> json) =>
      CreationSkillGroup(
        name: json['name']?.toString() ?? '',
        kind: json['kind']?.toString() ?? '',
        skills: _strings(json['skills']),
      );

  final String name;

  /// 魔術師クラスなど。
  final String kind;
  final List<String> skills;
}

/// スキルの習得条件（作成のときに確かめるもの。決意の消費は免除）。
/// type は class・skill・lifePath・trait・race・notRace・stat。
class CreationRequirement {
  const CreationRequirement(this.type, this.values, [this.min = 0]);

  factory CreationRequirement.fromJson(Map<String, dynamic> json) =>
      CreationRequirement(
        json['type']?.toString() ?? '',
        _strings(json['values']),
        (json['min'] as num?)?.toInt() ?? 0,
      );

  final String type;
  final List<String> values;
  final int min;
}

class CreationClass {
  const CreationClass({
    required this.name,
    this.kind = '',
    this.rank = 1,
    this.stats = const {},
    this.skills = const [],
    this.groups = const [],
    this.bonusSkills = const [],
    this.items = const [],
  });

  factory CreationClass.fromJson(Map<String, dynamic> json) => CreationClass(
    name: json['name']?.toString() ?? '',
    kind: json['kind']?.toString() ?? '',
    rank: (json['rank'] as num?)?.toInt() ?? 1,
    stats: _bonuses(json['stats']),
    skills: _strings(json['skills']),
    groups: _strings(json['groups']),
    bonusSkills: _list(json['bonusSkills'], CreationBonusSkills.fromJson),
    items: _list(json['items'], CreationItem.fromJson),
  );

  /// このクラスを習得していると選べる共通スキルの欄（CreationData.skillGroups の名前）。
  final List<String> groups;

  /// クラス習得時に選んで習得できるスキル。
  final List<CreationBonusSkills> bonusSkills;

  /// クラス習得時に取得するアイテム。
  final List<CreationItem> items;

  final String name;

  /// 戦士クラス・魔術師クラスなど。
  final String kind;
  final int rank;

  /// クラス能力値。
  final Map<String, int> stats;

  /// そのクラス自身のスキル（〈〇〇スキル〉。共通スキルは groups）。
  final List<String> skills;
}

/// HP・SP・SAN・MP（作成のときの効果で最大値が変わるもの）。
const creationResources = ['HP', 'SP', 'SAN', 'MP'];

/// 作成のときに自動で反映する効果（出身地・ライフパスのデータから読んだもの）。
class CreationEffects {
  const CreationEffects({
    this.exp = 0,
    this.det = 0,
    this.resourceAdds = const {},
    this.resourceRates = const {},
    this.freeSkills = const [],
    this.items = const [],
  });

  factory CreationEffects.fromJson(Object? json) {
    if (json is! Map) return const CreationEffects();
    final rates = json['resourceRates'];
    return CreationEffects(
      exp: (json['exp'] as num?)?.toInt() ?? 0,
      det: (json['det'] as num?)?.toInt() ?? 0,
      resourceAdds: _bonuses(json['resourceAdds']),
      resourceRates: {
        if (rates is Map)
          for (final e in rates.entries)
            if (e.value is num) e.key.toString(): (e.value as num).toDouble(),
      },
      freeSkills: _strings(json['freeSkills']).toList(),
      items: _list(json['items'], CreationItem.fromJson),
    );
  }

  /// 作成のときに取得するアイテム。
  final List<CreationItem> items;

  /// 作成のときに得る経験値・決意。
  final int exp;
  final int det;

  /// 最大値の加算（キーは HP・SP・SAN・MP）。
  final Map<String, int> resourceAdds;

  /// 最大値の倍率（キーは HP・SP・SAN・MP）。
  final Map<String, double> resourceRates;

  /// 決意を消費せずに習得してよいスキル（出身地の言語）。
  final List<String> freeSkills;

  /// 自動で反映するものの短い説明（「経験値+30 決意+30」「MP最大値+10」など）。
  List<String> get summary => [
    if (exp != 0 && exp == det)
      '経験値と決意+$exp'
    else ...[
      if (exp != 0) '経験値+$exp',
      if (det != 0) '決意+$det',
    ],
    for (final e in resourceAdds.entries)
      '${e.key}最大値${e.value >= 0 ? '+' : ''}${e.value}',
    for (final e in resourceRates.entries) '${e.key}最大値×${rateText(e.value)}',
  ];
}

/// 倍率を Bot（float の表示）と同じ書き方にする（1 は「1」、1.1 は「1.1」）。
String rateText(double rate) {
  final r = (rate * 10000).round() / 10000;
  return r == r.truncateToDouble() ? r.toInt().toString() : r.toString();
}

class CreationLifePath {
  const CreationLifePath({
    required this.name,
    this.group = '',
    this.ability = const {},
    this.restricted = false,
    this.unselectable = false,
    this.effects = const [],
    this.applied = const CreationEffects(),
    this.skillChoices = const [],
  });

  factory CreationLifePath.fromJson(Map<String, dynamic> json) =>
      CreationLifePath(
        name: json['name']?.toString() ?? '',
        group: json['group']?.toString() ?? '',
        ability: _bonuses(json['ability']),
        restricted: json['restricted'] == true,
        unselectable: json['unselectable'] == true,
        effects: _strings(json['effects']).toList(),
        applied: CreationEffects.fromJson(json['applied']),
        skillChoices: [
          for (final c in json['skillChoices'] as List<dynamic>? ?? const [])
            if (c is Map<String, dynamic>) CreationSkillChoice.fromJson(c),
        ],
      );

  /// このライフパスで、クラススキルの枠を使って習得するスキル。
  final List<CreationSkillChoice> skillChoices;

  /// 【パッシブ効果】の文。
  final List<String> effects;

  /// そのうち、作成のときに自動で反映するもの。
  final CreationEffects applied;

  /// 習得条件のあるライフパス。
  final bool restricted;

  /// 「通常選択不可」と書かれているライフパス（一覧で選べない）。
  final bool unselectable;

  final String name;

  /// 性格・経歴・心身・出自など。
  final String group;

  /// 能力値の補正（ライフパス能力値）。
  final Map<String, int> ability;

  String get bonusSummary => [
    for (final e in ability.entries)
      '${e.key}${e.value >= 0 ? '+' : ''}${e.value}',
  ].join(' ');
}

/// バースプレイス（出身地）。サーバーのデータベースの一覧から選ぶ。
class CreationBirthPlace {
  const CreationBirthPlace({
    required this.name,
    this.conditions = '',
    this.effects = const [],
    this.restricted = false,
    this.applied = const CreationEffects(),
  });

  factory CreationBirthPlace.fromJson(Map<String, dynamic> json) =>
      CreationBirthPlace(
        name: json['name']?.toString() ?? '',
        conditions: json['conditions']?.toString() ?? '',
        effects: [
          for (final e in (json['effects'] as List?) ?? const [])
            if (e != null && e.toString().isNotEmpty) e.toString(),
        ],
        restricted: json['restricted'] == true,
        applied: CreationEffects.fromJson(json['applied']),
      );

  final String name;

  /// 作成のときに自動で反映する効果。
  final CreationEffects applied;

  /// 【習得条件】の文（無ければ空）。
  final String conditions;

  /// 【パッシブ効果】の文。
  final List<String> effects;

  /// 習得条件のある出身地（天界など）。
  final bool restricted;

  /// 一覧に出す短い説明。
  String get summary => effects.join('\n');
}

/// 作成の画面に出す一覧（Bot の /api/character/creation-data）。
class CreationData {
  const CreationData({
    this.races = const [],
    this.commons = const [],
    this.classes = const [],
    this.lifePaths = const [],
    this.birthPlaces = const [],
    this.skillGroups = const [],
    this.skillRequirements = const {},
    this.startingItems = const [],
    this.storageLists = const [],
    this.coins = const {},
    this.startArea = '',
    this.fixedItemLists = creationFixedItemLists,
  });

  factory CreationData.fromJson(Map<String, dynamic> json) {
    List<T> list<T>(String key, T Function(Map<String, dynamic>) read) =>
        _list(json[key], read);
    final requirements = json['skillRequirements'];
    return CreationData(
      races: list('races', CreationRace.fromJson),
      commons: list('commons', CreationRace.fromJson),
      classes: list('classes', CreationClass.fromJson),
      lifePaths: list('lifePaths', CreationLifePath.fromJson),
      birthPlaces: list('birthPlaces', CreationBirthPlace.fromJson),
      skillGroups: list('skillGroups', CreationSkillGroup.fromJson),
      skillRequirements: {
        if (requirements is Map)
          for (final e in requirements.entries)
            e.key.toString(): _list(e.value, CreationRequirement.fromJson),
      },
      startingItems: list('startingItems', CreationItem.fromJson),
      storageLists: _strings(json['storageLists']).toList(),
      coins: _bonuses(json['coins']),
      startArea: json['startArea']?.toString() ?? '',
      fixedItemLists: switch (json['fixedItemLists']) {
        final Map<String, dynamic> m => {
          for (final e in m.entries) e.key: e.value.toString(),
        },
        _ => creationFixedItemLists,
      },
    );
  }

  /// 共通スキルの欄（〈魔術師共通スキル〉など）。
  final List<CreationSkillGroup> skillGroups;

  /// スキルの習得条件（作成のときに確かめるもの）。無いスキルは条件なし。
  final Map<String, List<CreationRequirement>> skillRequirements;

  /// ルールの初期所有品（サーバーのルールのデータ）。
  final List<CreationItem> startingItems;

  /// 初期所有品の記録先に選べる、所有品のリスト（?stg のリスト名）。
  final List<String> storageLists;

  /// 所持金（?coin）にも入れられる硬貨と、1枚のジルダ。
  final Map<String, int> coins;

  /// 作成したキャラクターの現在位置（Bot が登録のときに ?set area で登録する）。
  final String startArea;

  /// 記録先が決まっている初期所有品（アイテムの名前 → 記録先）。プレイヤーは選ばない。
  final Map<String, String> fixedItemLists;

  /// そのアイテムの記録先に選べるもの（硬貨は「所持金」も）。
  List<String> itemLists(String item) => [
    if (coins.containsKey(item)) creationWalletChoice,
    ...storageLists,
  ];

  CreationSkillGroup? skillGroup(String? name) =>
      _find(skillGroups, name, (g) => g.name);

  final List<CreationRace> races;

  /// 獣人共通などの、種族のまとまりごとの共通の分（name は「獣人」など）。
  final List<CreationRace> commons;
  final List<CreationClass> classes;
  final List<CreationLifePath> lifePaths;

  /// 出身地の一覧（条件の無いものが先）。古いサーバーでは空。
  final List<CreationBirthPlace> birthPlaces;

  CreationRace? race(String? name) => _find(races, name, (r) => r.name);
  CreationClass? classNamed(String? name) =>
      _find(classes, name, (c) => c.name);
  CreationLifePath? lifePath(String? name) =>
      _find(lifePaths, name, (l) => l.name);
  CreationBirthPlace? birthPlace(String? name) =>
      _find(birthPlaces, name?.trim(), (b) => b.name);

  /// 種族が属する共通の分（獣人なら獣人共通）。
  List<CreationRace> commonsOf(CreationRace race) => [
    for (final c in commons)
      if (race.kinds.contains(c.name)) c,
  ];

  static T? _find<T>(List<T> list, String? name, String Function(T) key) {
    if (name == null) return null;
    for (final x in list) {
      if (key(x) == name) return x;
    }
    return null;
  }
}

/// 作りかけのキャラクター。端末に保存して、続きから作れるようにする。
class CharacterDraft {
  CharacterDraft();

  String name = '';
  String gender = '';

  /// 顔アイコンの URL（登録の後に保存する。空なら設定しない）。
  String iconUrl = '';
  String? race;
  List<String> lifePaths = [];
  String birthPlace = '';

  /// 基礎能力値（code ごと）。ダイス（40+2d20）で決め、入れ替えだけできる。
  /// 成長・称号は作成のときは0、種族の倍率は選んだ種族から決まる（手では入れない）。
  Map<String, int> abilityBase = {};

  /// 基礎属性値（火〜土。1d100）。光と闇は0。
  Map<String, int> elementBase = {};

  /// 《一般》のほかに習得するクラス（2つまで）。
  List<String> extraClasses = [];

  /// 設定クラス（3つまで）。
  List<String> appliedClasses = [];

  /// クラスのスキル（7つまで）。
  List<String> classSkills = [];

  /// クラス習得時に選んで習得するスキル（クラスの名前ごと。ソーサラーの〈ソーサラースキル〉2つなど）。
  Map<String, List<String>> bonusSkills = {};

  /// ライフパスで習得するスキル（「ライフパス名#番号」ごと。クラススキルの枠を使う）。
  Map<String, List<String>> lifePathSkills = {};

  /// 種族スキル（3つまで）。
  List<String> raceSkills = [];

  /// 共通の種族の特性から選んだもの。
  List<String> chosenTraits = [];

  /// 称号《女神ウタレアの加護》を習得する。
  bool goddessTitle = true;

  /// 出身地の「決意を消費せずに習得してよい」スキルのうち、習得しないもの（ふだんは全部習得する）。
  List<String> declinedFreeSkills = [];

  /// 初期所有品の記録先（アイテムの名前ごと。?stg のリスト名、硬貨は「所持金」も）。プレイヤーが選ぶ。
  Map<String, String> itemLists = {};

  /// 習得クラス（《一般》と、選んだクラス）。
  List<String> get classes => [generalClass, ...extraClasses];

  /// 種族を選ぶ。種族スキル・特性の選択をやり直す（種族の倍率は種族から自動で決まる）。
  void chooseRace(CreationRace race) {
    this.race = race.name;
    raceSkills = [];
    chosenTraits = [];
  }

  /// 基礎能力値を10個とも振ったか。
  bool get abilitiesRolled =>
      creationAbilities.every((a) => abilityBase.containsKey(a.code));

  /// 基礎属性値（火〜土）を6個とも振ったか。
  bool get elementsRolled => creationElements
      .where((e) => e.rolled)
      .every((e) => elementBase.containsKey(e.code));

  /// 基礎能力値のダイス（40+2d20）を10回振り、上から順に入れる。並べ替えは swapAbilities で。
  void rollAbilities([Random? random]) {
    final r = random ?? Random.secure();
    abilityBase = {
      for (final a in creationAbilities)
        a.code: 40 + (r.nextInt(20) + 1) + (r.nextInt(20) + 1),
    };
  }

  /// 基礎属性値のダイス（1d100）を火〜土の6回振る。光と闇は0。
  void rollElements([Random? random]) {
    final r = random ?? Random.secure();
    elementBase = {
      for (final e in creationElements)
        e.code: e.rolled ? r.nextInt(100) + 1 : 0,
    };
  }

  /// 2つの能力値の基礎を入れ替える（出た値を好きな順に割り振るため）。
  void swapAbilities(String a, String b) => _swap(abilityBase, a, b);

  /// 2つの属性値の基礎を入れ替える。
  void swapElements(String a, String b) => _swap(elementBase, a, b);

  static void _swap(Map<String, int> map, String a, String b) {
    final x = map[a];
    final y = map[b];
    if (x == null || y == null) return;
    map[a] = y;
    map[b] = x;
  }

  Map<String, Object?> toJson() => {
    'name': name,
    'gender': gender,
    'iconUrl': iconUrl,
    'race': race,
    'lifePaths': lifePaths,
    'birthPlace': birthPlace,
    'abilityBase': abilityBase,
    'elementBase': elementBase,
    'extraClasses': extraClasses,
    'appliedClasses': appliedClasses,
    'classSkills': classSkills,
    'bonusSkills': bonusSkills,
    'lifePathSkills': lifePathSkills,
    'raceSkills': raceSkills,
    'chosenTraits': chosenTraits,
    'goddessTitle': goddessTitle,
    'declinedFreeSkills': declinedFreeSkills,
    'itemLists': itemLists,
  };

  factory CharacterDraft.fromJson(Map<String, dynamic> json) {
    Map<String, int> ints(String key) => _bonuses(json[key]);
    return CharacterDraft()
      ..name = json['name']?.toString() ?? ''
      ..gender = json['gender']?.toString() ?? ''
      ..iconUrl = json['iconUrl']?.toString() ?? ''
      ..race = json['race']?.toString()
      ..lifePaths = _strings(json['lifePaths']).toList()
      ..birthPlace = json['birthPlace']?.toString() ?? ''
      ..abilityBase = ints('abilityBase')
      ..elementBase = ints('elementBase')
      ..extraClasses = _strings(json['extraClasses']).toList()
      ..appliedClasses = _strings(json['appliedClasses']).toList()
      ..classSkills = _strings(json['classSkills']).toList()
      ..bonusSkills = {
        if (json['bonusSkills'] case final Map<String, dynamic> m)
          for (final e in m.entries) e.key: _strings(e.value).toList(),
      }
      ..lifePathSkills = {
        if (json['lifePathSkills'] case final Map<String, dynamic> m)
          for (final e in m.entries) e.key: _strings(e.value).toList(),
      }
      ..raceSkills = _strings(json['raceSkills']).toList()
      ..chosenTraits = _strings(json['chosenTraits']).toList()
      ..goddessTitle = json['goddessTitle'] != false
      ..declinedFreeSkills = _strings(json['declinedFreeSkills']).toList()
      ..itemLists = {
        if (json['itemLists'] case final Map<String, dynamic> m)
          for (final e in m.entries) e.key: e.value.toString(),
      };
  }
}

/// float（32ビット）に丸める。Bot の float の計算と同じ結果にするため。
double _f32(double value) => (Float32List(1)..[0] = value)[0];

/// 能力値1つ分の内訳。
class AbilityLine {
  const AbilityLine({
    required this.name,
    required this.base,
    required this.growth,
    required this.life,
    required this.classValue,
    required this.title,
    required this.racePercent,
  });

  final String name;
  final int base;
  final int growth;
  final int life;
  final int classValue;
  final int title;
  final int racePercent;

  int get sum => base + growth + life + classValue + title;

  /// （基礎+成長+ライフパス+クラス+称号）×種族（切り捨て）。
  int get total => sum * racePercent ~/ 100;

  /// 種族の倍率の表示（110 なら 1.1）。
  String get raceText => percentText(racePercent);

  /// Bot の表示と同じ形。
  String get statusText =>
      '$total((基礎$base+成長$growth+ライフパス$life+クラス$classValue+称号$title)×種族$raceText)';
}

class ElementLine {
  const ElementLine({
    required this.name,
    required this.base,
    required this.title,
    required this.racePercent,
  });

  final String name;
  final int base;
  final int title;
  final int racePercent;

  /// Bot と同じ float の計算（種族の倍率 × (基礎+称号)）の切り捨て。
  int get total => _f32(_f32(racePercent / 100) * (base + title)).truncate();

  String get raceText => percentText(racePercent);

  String get statusText => '$total((基礎$base+称号$title)×種族$raceText)';
}

/// 110 → 「1.1」、100 → 「1」、125 → 「1.25」。
String percentText(int percent) {
  final whole = percent ~/ 100;
  final rest = (percent % 100).abs();
  if (rest == 0) return '${percent < 0 && whole == 0 ? '-' : ''}$whole';
  final fraction = rest
      .toString()
      .padLeft(2, '0')
      .replaceAll(RegExp(r'0+$'), '');
  return '${percent < 0 && whole == 0 ? '-' : ''}$whole.$fraction';
}

/// 確認の項目。ok が false なら登録の前に直したほうがよいもの。blocking なら登録できない。
class CreationCheck {
  const CreationCheck(
    this.label,
    this.ok, {
    this.blocking = false,
    this.detail = '',
    this.note = '',
  });

  final String label;
  final bool ok;
  final bool blocking;
  final String detail;

  /// このままで登録できるときに添える案内（まだ選べる数など）。
  final String note;
}

/// 作りかけのキャラクターから計算したシート。
class CreationSheet {
  CreationSheet(this.draft, this.data);

  final CharacterDraft draft;
  final CreationData data;

  CreationRace? get race => data.race(draft.race);

  List<CreationRace> get commons {
    final r = race;
    return r == null ? const [] : data.commonsOf(r);
  }

  /// 種族スキルの候補（種族のスキルと、共通の分のスキル）。
  List<String> get raceSkillChoices =>
      {...?race?.skills, for (final c in commons) ...c.skills}.toList();

  /// 選ばなければならない種族スキルの数（上限まで。候補が少ない種族は候補の数）。
  int get requiredRaceSkills => raceSkillChoices.length < creationMaxRaceSkills
      ? raceSkillChoices.length
      : creationMaxRaceSkills;

  /// 種族の特性（選ばずに習得するもの）。
  List<String> get fixedTraits => [
    ...?race?.fixedTraits,
    ...?race?.traits.where((_) => (race?.traitChoices ?? 0) == 0),
  ];

  /// 選んで習得する特性の候補と、選ぶ数（種族と共通の分）。
  List<({String from, List<String> choices, int count})> get traitChoices {
    final r = race;
    if (r == null) return const [];
    return [
      if (r.traitChoices > 0)
        (from: r.name, choices: r.traits, count: r.traitChoices),
      for (final c in commons)
        if (c.traits.isNotEmpty)
          (
            from: '${c.name}共通',
            choices: c.traits.where((t) => !r.prohibited.contains(t)).toList(),
            count: c.traitChoices == 0
                ? c.traits.where((t) => !r.prohibited.contains(t)).length
                : c.traitChoices,
          ),
    ];
  }

  /// 習得する特性（決まっている分と、選んだ分）。
  List<String> get traits {
    final choices = {for (final c in traitChoices) ...c.choices};
    final common = [
      for (final c in traitChoices)
        if (c.count >= c.choices.length) ...c.choices,
    ];
    return {
      ...fixedTraits,
      ...common,
      ...draft.chosenTraits.where(choices.contains),
    }.toList();
  }

  List<CreationLifePath> get lifePaths => [
    for (final name in draft.lifePaths) ?data.lifePath(name),
  ];

  List<CreationClass> get appliedClasses => [
    for (final name in draft.appliedClasses) ?data.classNamed(name),
  ];

  int get appliedRank => appliedClasses.fold(0, (sum, c) => sum + c.rank);

  List<CreationClass> get learnedClasses => [
    for (final name in draft.classes) ?data.classNamed(name),
  ];

  /// 習得したクラスで習得できるスキル。クラス自身のスキル（title は《ナイト》など）と、
  /// 共通スキルの欄（title は〈魔術師共通スキル〉など）を別々に出す。習得条件を満たさないものは出さない。
  List<({String title, List<String> skills})> get classSkillChoices {
    final bonus = {for (final l in draft.bonusSkills.values) ...l};
    List<String> usable(List<String> skills) => [
      for (final s in skills)
        if (!bonus.contains(s) && meets(s)) s,
    ];
    final groups = <String>{for (final c in learnedClasses) ...c.groups};
    return [
      for (final c in learnedClasses)
        (title: '《${c.name}》のスキル', skills: usable(c.skills)),
      for (final g in groups)
        if (data.skillGroup(g) case final group?)
          (title: '〈${group.name}〉', skills: usable(group.skills)),
    ];
  }

  /// クラス習得時に選んで習得できるスキル（ソーサラーなど）。習得条件を満たさないものは出さない。
  List<({String className, CreationBonusSkills bonus, List<String> skills})>
  get bonusSkillChoices => [
    for (final c in learnedClasses)
      for (final b in c.bonusSkills)
        (
          className: c.name,
          bonus: b,
          skills: [
            for (final s in b.skills)
              if (!draft.classSkills.contains(s) && meets(s)) s,
          ],
        ),
  ];

  /// 選んだクラス習得時のスキル（選べるものだけ）。
  List<String> get bonusSkills => [
    for (final choice in bonusSkillChoices)
      ...?draft.bonusSkills[choice.className]?.where(choice.skills.contains),
  ];

  /// 選んだライフパスで習得できるスキル（クラススキルの枠を使う）。ライフパスで習得するので、習得条件は確かめない。
  List<
    ({
      String key,
      String lifePath,
      CreationSkillChoice choice,
      List<String> skills,
    })
  >
  get lifePathSkillChoices => [
    for (final l in chosenLifePaths)
      for (var i = 0; i < l.skillChoices.length; i++)
        (
          key: '${l.name}#$i',
          lifePath: l.name,
          choice: l.skillChoices[i],
          skills: [
            for (final s in l.skillChoices[i].skills)
              if (!draft.classSkills.contains(s)) s,
          ],
        ),
  ];

  /// 選んだライフパスのスキル（選べるものだけ）。
  List<String> get lifePathSkills => [
    for (final c in lifePathSkillChoices)
      ...?draft.lifePathSkills[c.key]?.where(c.skills.contains),
  ];

  /// ライフパスのスキルが使うクラススキルの枠（選んだ欄ごとに、その欄の消費する数）。
  int get lifePathSlotCount => lifePathSkillChoices
      .where((c) => draft.lifePathSkills[c.key]?.any(c.skills.contains) == true)
      .fold(0, (sum, c) => sum + c.choice.slots);

  /// 選んだクラスのスキル（いま選べるものだけ）。
  List<String> get classSkills {
    final usable = {for (final c in classSkillChoices) ...c.skills};
    return draft.classSkills.where(usable.contains).toList();
  }

  /// クラススキル7個の数（制限に入らないクラス習得時のスキルは数えない）。
  int get classSkillCount =>
      classSkills.length +
      lifePathSlotCount +
      [
        for (final choice in bonusSkillChoices)
          if (!choice.bonus.outsideLimit)
            ...?draft.bonusSkills[choice.className]?.where(
              choice.skills.contains,
            ),
      ].length;

  /// 習得条件（決意の消費は免除）を満たすか。
  bool meets(String skill) =>
      (data.skillRequirements[skill] ?? const []).every(_meets);

  bool _meets(CreationRequirement r) {
    final race = this.race;
    final raceNames = {
      if (race != null) ...[race.name, ...race.kinds],
      for (final c in commons) c.name,
    };
    return switch (r.type) {
      'class' => r.values.any(draft.classes.contains),
      'skill' => r.values.any(
        {
          ...draft.classSkills,
          ...draft.raceSkills,
          ...freeSkills,
          for (final l in draft.bonusSkills.values) ...l,
          for (final l in draft.lifePathSkills.values) ...l,
        }.contains,
      ),
      'lifePath' => r.values.any(draft.lifePaths.contains),
      'trait' => r.values.any(traits.contains),
      'race' => r.values.any(raceNames.contains),
      'notRace' => race != null && !r.values.contains(race.name),
      'stat' => r.values.any((name) => statTotal(name) >= r.min),
      _ => false,
    };
  }

  /// 能力値（「生命」など）か属性値（「火」など）の値。
  int statTotal(String name) {
    for (final a in abilities) {
      if (a.name == name) return a.total;
    }
    for (final e in elements) {
      if (e.name == name) return e.total;
    }
    return 0;
  }

  /// 選べなくなったスキル（クラスを外した・ライフパスを変えたなど）を選んだものから外す。変えたら true。
  bool pruneSkills() {
    var changed = false;
    // 条件のスキルを外すと、ほかのスキルが選べなくなることがあるので、変わらなくなるまで繰り返す
    for (var i = 0; i < 10; i++) {
      final keepClass = classSkills;
      final keepBonus = {
        for (final choice in bonusSkillChoices)
          choice.className: [
            ...?draft.bonusSkills[choice.className]?.where(
              choice.skills.contains,
            ),
          ],
      };
      final keepLife = {
        for (final c in lifePathSkillChoices)
          if (draft.lifePathSkills[c.key]?.where(c.skills.contains).toList()
              case final list? when list.isNotEmpty)
            c.key: list,
      };
      final same =
          keepLife.length == draft.lifePathSkills.length &&
          keepLife.entries.every(
            (e) => e.value.length == draft.lifePathSkills[e.key]?.length,
          ) &&
          keepClass.length == draft.classSkills.length &&
          keepBonus.length == draft.bonusSkills.length &&
          keepBonus.entries.every(
            (e) => e.value.length == draft.bonusSkills[e.key]?.length,
          );
      if (same) return changed;
      draft.classSkills = keepClass;
      draft.lifePathSkills = keepLife;
      draft.bonusSkills = {
        for (final e in keepBonus.entries)
          if (e.value.isNotEmpty) e.key: e.value,
      };
      changed = true;
    }
    return changed;
  }

  /// 初期所有品（ルールの分と、出身地・ライフパス・習得したクラスで取得するもの）。同じアイテムは個数を足す。
  List<CreationItem> get startingItems {
    final counts = <String, int>{};
    for (final item in [
      ...data.startingItems,
      for (final e in _applied) ...e.items,
      for (final c in learnedClasses) ...c.items,
    ]) {
      counts[item.name] = (counts[item.name] ?? 0) + item.count;
    }
    return [for (final e in counts.entries) CreationItem(e.key, e.value)];
  }

  /// 初期所有品の記録先（選んでいないもの・選べないものは null）。硬貨は、選ぶまでは「所持金」。
  String? itemList(String item) {
    if (data.fixedItemLists[item] case final fixed?) return fixed;
    final lists = data.itemLists(item);
    final chosen =
        draft.itemLists[item] ??
        (data.coins.containsKey(item) ? creationWalletChoice : null);
    return lists.contains(chosen) ? chosen : null;
  }

  /// 所持金に入れる硬貨の合計（ジルダ）。
  int get startingZilda => startingItems
      .where((i) => itemList(i.name) == creationWalletChoice)
      .fold(0, (sum, i) => sum + (data.coins[i.name] ?? 0) * i.count);

  List<AbilityLine> get abilities => [
    for (final a in creationAbilities)
      AbilityLine(
        name: a.name,
        base: draft.abilityBase[a.code] ?? 0,
        growth: 0,
        life: lifePaths.fold(0, (sum, l) => sum + (l.ability[a.name] ?? 0)),
        classValue: appliedClasses.fold(
          0,
          (sum, c) => sum + (c.stats[a.name] ?? 0),
        ),
        title: 0,
        racePercent: 100 + (race?.ability[a.name] ?? 0),
      ),
  ];

  List<ElementLine> get elements => [
    for (final e in creationElements)
      ElementLine(
        name: e.name,
        base: draft.elementBase[e.code] ?? 0,
        title: 0,
        racePercent: 100 + (race?.element[e.name] ?? 0),
      ),
  ];

  int _total(String name) => abilities.firstWhere((a) => a.name == name).total;

  /// 選んだ出身地（一覧に無い名前なら null）。
  CreationBirthPlace? get birthPlace => data.birthPlace(draft.birthPlace);

  /// 選んだライフパス（一覧にあるもの）。
  List<CreationLifePath> get chosenLifePaths => [
    for (final name in draft.lifePaths) ?data.lifePath(name),
  ];

  /// 作成のときに自動で反映する効果（ライフパスと出身地）。
  List<CreationEffects> get _applied => [
    for (final l in chosenLifePaths) l.applied,
    if (birthPlace case final b?) b.applied,
  ];

  /// 作成のときに得る経験値・決意。
  int get exp => _applied.fold(0, (sum, e) => sum + e.exp);
  int get det => _applied.fold(0, (sum, e) => sum + e.det);

  /// リソースの最大値の倍率（ライフパスの「×1.1」などを掛け合わせる。小数4桁まで）。
  double resourceRate(String key) =>
      (_applied.fold(1.0, (r, e) => r * (e.resourceRates[key] ?? 1)) * 10000)
          .round() /
      10000;

  /// リソースの最大値の加算。
  int resourceAdd(String key) =>
      _applied.fold(0, (sum, e) => sum + (e.resourceAdds[key] ?? 0));

  /// 出身地の言語など、決意を消費せずに習得するスキル。
  List<String> get freeSkills => [
    for (final s in birthPlace?.applied.freeSkills ?? const <String>[])
      if (!draft.declinedFreeSkills.contains(s)) s,
  ];

  /// HP最大値のもと = [生命]×7 + [筋力]×3
  int get hpBase => _total('生命') * 7 + _total('筋力') * 3;

  /// SP最大値のもと = ([筋力]×7 + [敏捷]×3) × 0.1
  int get spBase =>
      _f32(_f32(0.1) * (_total('筋力') * 7 + _total('敏捷') * 3)).truncate();

  /// SAN最大値のもと = [精神]×7 + [知力]×3
  int get sanBase => _total('精神') * 7 + _total('知力') * 3;

  /// MP最大値のもと = ([魔力]×7 + [精神]×3) × 0.05
  int get mpBase =>
      _f32(_f32(0.05) * (_total('魔力') * 7 + _total('精神') * 3)).truncate();

  int resourceBase(String key) => switch (key) {
    'HP' => hpBase,
    'SP' => spBase,
    'SAN' => sanBase,
    _ => mpBase,
  };

  /// 最大値 = もと × 倍率 + 加算（Bot と同じ float の計算で、小数は切り捨て）。
  int resourceMax(String key) => _f32(
    _f32(resourceBase(key) * _f32(resourceRate(key))) + resourceAdd(key),
  ).truncate();

  int get hp => resourceMax('HP');
  int get sp => resourceMax('SP');
  int get san => resourceMax('SAN');
  int get mp => resourceMax('MP');

  int get baseAbilitySum => abilities.fold(0, (sum, a) => sum + a.base);

  List<String> get titles => [if (draft.goddessTitle) creationTitle];

  List<CreationCheck> get checks {
    final name = draft.name.trim();
    final r = race;
    final bases = [
      for (final a in creationAbilities) draft.abilityBase[a.code],
    ];
    final elementBases = [
      for (final e in creationElements)
        if (e.rolled) draft.elementBase[e.code],
    ];
    bool inRange(int? v, ({int min, int max}) range) =>
        v != null && v >= range.min && v <= range.max;
    final traitsOk = traitChoices.every((c) {
      final picked = draft.chosenTraits.where(c.choices.contains).length;
      return c.count >= c.choices.length || picked == c.count;
    });
    final rankLimit = classRankLimit(1);
    return [
      CreationCheck(
        '名前',
        name.isNotEmpty && name.length <= 50 && !name.contains(RegExp(r'\s')),
        blocking: true,
        detail: '空白は使えません（50文字まで）',
      ),
      CreationCheck('種族', r != null, blocking: true, detail: '種族を選んでください'),
      CreationCheck(
        '基礎能力値',
        bases.every((v) => inRange(v, baseAbilityRange)),
        detail: 'ダイス（40+2d20）を振ってください',
      ),
      CreationCheck(
        '基礎属性値',
        elementBases.every((v) => inRange(v, baseElementRange)),
        detail: 'ダイス（1d100）を振ってください',
      ),
      CreationCheck(
        '種族スキル',
        r == null || draft.raceSkills.length == requiredRaceSkills,
        blocking: true,
        detail:
            '種族スキルを$requiredRaceSkillsつ選んでください（いま${draft.raceSkills.length}つ）',
      ),
      CreationCheck('種族特性', traitsOk, detail: '選ぶ特性の数を合わせてください'),
      CreationCheck(
        'ライフパス',
        draft.lifePaths.length <= creationMaxLifePaths,
        blocking: true,
        detail: '$creationMaxLifePathsつまでにしてください',
        note: draft.lifePaths.length < creationMaxLifePaths
            ? 'あと${creationMaxLifePaths - draft.lifePaths.length}つ選べます（このままでも登録できます）'
            : '',
      ),
      CreationCheck(
        '性別',
        draft.gender.trim().isNotEmpty &&
            !draft.gender.trim().contains(RegExp(r'\s')),
        blocking: true,
        detail: '空白は使えません（?set sta で登録します）',
      ),
      if (r?.fixedGender case final fixed?)
        CreationCheck(
          '種族の性別',
          draft.gender.trim() == fixed,
          blocking: true,
          detail: '${r!.name}の性別は「$fixed」に決まっています',
        ),
      CreationCheck(
        'クラス',
        draft.extraClasses.length <= creationMaxExtraClasses &&
            draft.extraClasses.every((n) => data.classNamed(n)?.rank == 1) &&
            !draft.extraClasses.contains(generalClass),
        detail: '《一般》とランク1のクラスを$creationMaxExtraClassesつまで',
      ),
      CreationCheck(
        '設定クラス',
        draft.appliedClasses.length <= creationMaxAppliedClasses &&
            draft.appliedClasses.every(draft.classes.contains) &&
            appliedRank <= rankLimit,
        blocking:
            draft.appliedClasses.length > creationMaxAppliedClasses ||
            !draft.appliedClasses.every(draft.classes.contains),
        detail: '$creationMaxAppliedClassesつまで・合計ランク$rankLimitまで',
      ),
      CreationCheck(
        'スキル',
        classSkillCount <= creationMaxClassSkills &&
            bonusSkillChoices.every(
              (c) =>
                  (draft.bonusSkills[c.className]?.length ?? 0) <=
                  c.bonus.count,
            ) &&
            lifePathSkillChoices.every(
              (c) =>
                  (draft.lifePathSkills[c.key]?.length ?? 0) <= c.choice.choose,
            ),
        detail: '習得したクラスから$creationMaxClassSkillsつまで',
      ),
      CreationCheck(
        'バースプレイス',
        draft.birthPlace.trim().isNotEmpty,
        blocking: true,
        detail: '出身地を選んでください',
      ),
      CreationCheck(
        '初期所有品の記録先',
        startingItems.every((i) => itemList(i.name) != null),
        blocking: true,
        detail: 'アイテムごとに、入れるリストを選んでください',
      ),
    ];
  }

  /// 登録できるか（名前・種族・設定クラスが正しいこと）。
  bool get canRegister => checks.every((c) => c.ok || !c.blocking);

  List<String> get skills => {
    ...classSkills,
    ...lifePathSkills,
    ...bonusSkills,
    ...draft.raceSkills,
    ...freeSkills,
  }.toList();

  /// Bot のステータスの表示（?show sta）と同じ形の文。
  String get statusText {
    final b = StringBuffer()
      ..writeln('●基本')
      ..writeln('【名前】${draft.name.trim()}')
      ..writeln('【種族】${draft.race ?? ''}')
      ..writeln('【性別】${draft.gender.trim()}')
      ..writeln('【ライフパス】${draft.lifePaths.join(', ')}')
      ..writeln('【バースプレイス】${draft.birthPlace.trim()}')
      ..writeln('●能力値');
    for (final a in abilities) {
      b.writeln('【${a.name}】${a.statusText}');
    }
    b.writeln('●属性値');
    for (final e in elements) {
      b.writeln('【${e.name}属性】${e.statusText}');
    }
    b.writeln('●リソース');
    for (final key in creationResources) {
      b.writeln(
        '【$key最大値】${resourceMax(key)}'
        '(${resourceBase(key)}×${rateText(resourceRate(key))}+${resourceAdd(key)})',
      );
    }
    b
      ..writeln('●成長')
      ..writeln('【レベル】1')
      ..writeln('【経験値】$exp')
      ..writeln('【決意】$det');
    void list(String head, List<String> items) {
      b.writeln('●$head');
      if (items.isNotEmpty) b.writeln(items.join(', '));
    }

    list('習得称号', titles);
    list('習得クラス', draft.classes);
    list('設定クラス', draft.appliedClasses);
    list('習得特性', traits);
    list('習得スキル', skills);
    b.write('●ディスティニースパイク');
    return b.toString();
  }

  /// 登録の要求（Bot の /api/character/create）。[password] は、このキャラクターのログインに使うパスワード
  /// （作りかけには残さず、登録のときにだけ渡す）。
  Map<String, Object?> request(String appUserId, {String password = ''}) => {
    'appUserId': appUserId,
    'name': draft.name.trim(),
    'password': password,
    'race': draft.race ?? '',
    'gender': draft.gender.trim(),
    'lifePaths': draft.lifePaths,
    'birthPlace': draft.birthPlace.trim(),
    'abilities': {
      for (final (i, a) in creationAbilities.indexed)
        a.code: {
          'base': abilities[i].base,
          'growth': abilities[i].growth,
          'life': abilities[i].life,
          'class': abilities[i].classValue,
          'title': abilities[i].title,
          'racePercent': abilities[i].racePercent,
        },
    },
    'elements': {
      for (final (i, e) in creationElements.indexed)
        e.code: {
          'base': elements[i].base,
          'title': elements[i].title,
          'racePercent': elements[i].racePercent,
        },
    },
    'titles': titles,
    'classes': draft.classes,
    'appliedClasses': draft.appliedClasses,
    'traits': traits,
    'skills': skills,
    'exp': exp,
    'det': det,
    'resourceRates': {
      for (final key in creationResources)
        if (resourceRate(key) != 1) key: resourceRate(key),
    },
    'resourceAdds': {
      for (final key in creationResources)
        if (resourceAdd(key) != 0) key: resourceAdd(key),
    },
    // 装備の画面の最大値（?set res）と、初期所有品の記録先（?coin・?stg）、顔アイコン（?set icon）
    'resourceMax': {for (final key in creationResources) key: resourceMax(key)},
    'items': [
      for (final item in startingItems)
        {'name': item.name, 'count': item.count, 'list': itemList(item.name)},
    ],
    if (draft.iconUrl.trim() case final icon when icon.isNotEmpty)
      'iconUrl': icon,
  };
}
