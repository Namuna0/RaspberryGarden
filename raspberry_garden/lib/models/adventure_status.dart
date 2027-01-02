import 'dart:convert';

import '../utils/discord_text.dart';
import 'battle_status.dart';
import 'pending_gain.dart';

/// 冒険の画面の状態。今いるエリアと、戦闘の外の宣言の案内。
class AdventureStatus {
  const AdventureStatus({
    required this.name,
    required this.area,
    this.battle = false,
    this.channel = '',
    this.areaChannel = false,
    this.party = const AdventureParty(),
    this.others = const [],
    this.prompt,
    this.result,
    this.gains = const [],
    this.tag = '',
    this.signature = '',
  });

  /// サーバーが付けた返事の印（次に読むときに送る）。付けないサーバーでは空。
  final String tag;

  /// 前回と同じ内容かを見分けるもの（サーバーが付けた印。無ければ返事そのもの）。空なら見分けない。
  final String signature;

  /// [other] と同じ返事から作られたか（同じなら、画面を描き直さなくてよい）。
  bool sameAs(AdventureStatus? other) =>
      other != null && signature.isNotEmpty && signature == other.signature;

  factory AdventureStatus.fromJson(Map<String, dynamic> json) {
    final area = json['area'];
    final prompt = json['prompt'];
    final party = json['party'];
    final result = json['result'];
    final tag = json['tag']?.toString() ?? '';
    return AdventureStatus(
      name: json['name']?.toString() ?? '',
      area: area is Map<String, dynamic>
          ? AdventureArea.fromJson(area)
          : const AdventureArea(name: ''),
      battle: json['battle'] == true,
      channel: json['channel']?.toString() ?? '',
      areaChannel: json['areaChannel'] == true,
      party: party is Map<String, dynamic>
          ? AdventureParty.fromJson(party)
          : const AdventureParty(),
      others: [
        for (final o in json['others'] as List<dynamic>? ?? [])
          if (o is Map<String, dynamic>) OtherBattle.fromJson(o),
      ],
      prompt: prompt is Map<String, dynamic>
          ? BattlePrompt.fromJson(prompt)
          : null,
      result: result is Map<String, dynamic>
          ? AdventureResult.fromJson(result)
          : null,
      gains: PendingGain.listFrom(json['gains']),
      tag: tag,
      signature: tag.isEmpty ? jsonEncode(json) : tag,
    );
  }

  /// ログインしているキャラクターの名前。
  final String name;

  /// 今いるエリア。
  final AdventureArea area;

  /// 自分が参加している戦闘の画面が開いているか（遭遇・探索・戦闘中）。このときの案内はバトルの画面で出す。
  final bool battle;

  /// 宣言の案内と結果を出すチャンネルの名前（現在地のエリアのチャンネル。無ければアプリのチャンネル）。
  final String channel;

  /// エリアのチャンネルか（false ならエリアにチャンネルが登録されておらず、アプリのチャンネル）。
  final bool areaChannel;

  /// 自分のパーティー。入っていなければ、このエリアで参加できるパーティー。
  final AdventureParty party;

  /// 同じエリアで、ほかの人が始めている戦闘。自分の操作は止まらない。
  final List<OtherBattle> others;

  /// Bot が今求めている案内（無ければ null）。
  final BattlePrompt? prompt;

  /// このキャラクターが最後に済ませた宣言の結果（無ければ null）。まだ見せていないものを、結果の窓で見せる。
  final AdventureResult? result;

  /// 記録待ちの入手（記録先のリストを、窓で選んでもらう）。
  final List<PendingGain> gains;

  /// 宣言できる手段の一覧（?dec で開く「使用するスキルを選択してください。」）か。
  /// この案内は窓ではなく、冒険の画面の中に並べる。
  bool get hasMenu => prompt != null && isMenuPrompt(prompt!);

  static bool isMenuPrompt(BattlePrompt prompt) =>
      prompt.choices.isNotEmpty && prompt.text.contains('使用するスキルを選択');
}

/// 宣言の結果。処理結果の行（判定の成否・入手など）と、データベースに記録した内容。
class AdventureResult {
  const AdventureResult({
    required this.id,
    this.log = const [],
    this.records = const [],
  });

  factory AdventureResult.fromJson(Map<String, dynamic> json) =>
      AdventureResult(
        id: json['id']?.toString() ?? '',
        log: [
          for (final l in json['log'] as List<dynamic>? ?? []) appText(l.toString()),
        ],
        records: [
          for (final r in json['records'] as List<dynamic>? ?? []) appText(r.toString()),
        ],
      );

  /// 結果の番号（結果ごとに違う）。
  final String id;

  /// 処理結果の行。
  final List<String> log;

  /// データベースに記録した内容（HP などの増減・消費・支払いと、入手したジルダを記録した ?coin の表示）。
  /// 入手したアイテムは、ここには入らない（記録先のリストを選んでから記録する）。
  final List<String> records;

  /// 結果の窓に出す文章。[filed] は、記録先を選んで記録した入手の表示。[pending] は、まだ記録していない入手。
  String describe({
    List<String> filed = const [],
    List<String> pending = const [],
  }) => [
    if (log.isEmpty) '処理しました。' else ...log,
    '',
    '✥記録した内容',
    if (records.isEmpty && filed.isEmpty)
      pending.isEmpty ? 'アイテム・ジルダ・HPなどの増減はありません。' : 'まだ記録していません。'
    else ...[
      ...records,
      ...filed,
    ],
    if (pending.isNotEmpty) ...[
      '',
      '✥記録待ち（まだ記録していません）',
      ...pending,
      '「入手を記録する」から、記録先を選んで記録できます。',
    ],
  ].join('\n');

  /// 結果の窓に出す文章（入手の記録が無いとき）。
  String get text => describe();

  /// 続けて宣言した結果（回数を決めた採取）を1つにまとめる。処理結果は「✥N回目」ごとに、記録した内容は順に並べる。
  /// [stopped] は、決めた回数の途中で止めたときの理由（最後に出す）。
  static AdventureResult combine(
    List<AdventureResult> results, {
    String stopped = '',
  }) => AdventureResult(
    id: results.isEmpty ? '' : results.last.id,
    log: [
      for (final (i, r) in results.indexed) ...[
        if (i > 0) '',
        '✥${i + 1}回目',
        if (r.log.isEmpty) '処理しました。' else ...r.log,
      ],
      if (stopped.isNotEmpty) ...['', '✥途中で止めました', stopped],
    ],
    records: [for (final r in results) ...r.records],
  );
}

/// エリアの情報（ルールブックの記載）。
class AdventureArea {
  const AdventureArea({
    required this.name,
    this.region = '',
    this.categories = const [],
    this.town = false,
    this.flavor = '',
    this.rules = const [],
    this.facilities = const [],
    this.commonShop = const [],
  });

  factory AdventureArea.fromJson(Map<String, dynamic> json) => AdventureArea(
    name: json['name']?.toString() ?? '',
    region: json['region']?.toString() ?? '',
    categories: [
      for (final c in json['categories'] as List<dynamic>? ?? []) c.toString(),
    ],
    town: json['town'] == true,
    flavor: json['flavor']?.toString() ?? '',
    rules: [
      for (final r in json['rules'] as List<dynamic>? ?? [])
        (
          name: (r as Map<String, dynamic>)['name']?.toString() ?? '',
          text: r['text']?.toString() ?? '',
        ),
    ],
    facilities: [
      for (final f in json['facilities'] as List<dynamic>? ?? [])
        AdventureFacility.fromJson(f as Map<String, dynamic>),
    ],
    commonShop: [
      for (final f in json['commonShop'] as List<dynamic>? ?? [])
        AdventureFacility.fromJson(f as Map<String, dynamic>),
    ],
  );

  final String name;

  /// 地方（「マーゼランド王国」など）。
  final String region;
  final List<String> categories;

  /// 町のエリアか。
  final bool town;

  /// エリアの説明の文章。
  final String flavor;

  /// エリア全体のルール（エリア効果・治安レベル・環境効果など）。見出しの無いものは name が空。
  final List<({String name, String text})> rules;
  final List<AdventureFacility> facilities;

  /// 共通商店の施設（町エリアなら何処でも利用できる。名前は「共通商店：武器屋」）。
  final List<AdventureFacility> commonShop;
}

/// 共通商店の施設と、その品の見出しに付く頭。
const commonShopPrefix = '共通商店：';

/// 今いるチャンネルのパーティー（?add party で集まったキャラクター）。
class AdventureParty {
  const AdventureParty({
    this.members = const [],
    this.joined = false,
    this.locked = '',
  });

  factory AdventureParty.fromJson(Map<String, dynamic> json) => AdventureParty(
    members: [
      for (final m in json['members'] as List<dynamic>? ?? []) m.toString(),
    ],
    joined: json['joined'] == true,
    locked: json['locked']?.toString() ?? '',
  );

  /// メンバーの名前（参加した順）。
  final List<String> members;

  /// 自分のキャラクターが入っているか。
  final bool joined;

  /// 今は参加・離脱できない理由（できるなら空）。
  final String locked;
}

/// 同じエリアで、ほかの人が始めている戦闘。
class OtherBattle {
  const OtherBattle({required this.members, this.canJoin = false});

  factory OtherBattle.fromJson(Map<String, dynamic> json) => OtherBattle(
    members: [
      for (final m in json['members'] as List<dynamic>? ?? []) m.toString(),
    ],
    canJoin: json['join'] == true,
  );

  /// 戦っている人の名前。
  final List<String> members;

  /// 今から参加できるか（遭遇してから、戦闘を始める前まで）。
  final bool canJoin;
}

/// エリアの施設と、そこでできること（宿泊・購入など）。
class AdventureFacility {
  const AdventureFacility({
    required this.name,
    this.actions = const [],
    this.details = const [],
  });

  factory AdventureFacility.fromJson(Map<String, dynamic> json) =>
      AdventureFacility(
        name: json['name']?.toString() ?? '',
        actions: [
          for (final a in json['actions'] as List<dynamic>? ?? []) a.toString(),
        ],
        details: [
          for (final d in json['details'] as List<dynamic>? ?? [])
            if (d is Map<String, dynamic>) AdventureActionDetail.fromJson(d),
        ],
      );

  final String name;
  final List<String> actions;

  /// 行動ごとの説明と行き先（古い Bot からは届かない）。
  final List<AdventureActionDetail> details;

  /// 行動の説明。届いていなければ null。
  AdventureActionDetail? detailOf(String action) {
    for (final d in details) {
      if (d.name == action) return d;
    }
    return null;
  }

  /// 行動の中身の種類。Bot が中身（料金・効果など）から決めたものを使い、届いていなければ名前から決める。
  String serviceOf(String action) {
    final sent = detailOf(action)?.kind ?? '';
    return sent.isNotEmpty ? sent : _namedServices[action.trim()] ?? '';
  }

  /// 施設のボタンから宣言できる行動か（行き先は、行き先を選ぶ窓から宣言する）。
  bool declares(String action) {
    final service = serviceOf(action);
    return service.isNotEmpty && service != 'travel';
  }

  /// 押した先で宣言できる行動か（施設のボタンの色を決める）。
  /// 行き先も、開いた窓で行き先を選ぶと移動を宣言するので、ほかの宣言と同じ色にする。
  bool offers(String action) =>
      serviceOf(action).isNotEmpty ||
      (detailOf(action)?.destinations.isNotEmpty ?? false);

  /// 行き先を選ぶ行動か。
  bool travels(String action) =>
      serviceOf(action) == 'travel' || isTravelAction(action);
}

/// 施設の行動の説明（エリアのデータの文章）と、「行き先」などで移れるエリア。
class AdventureActionDetail {
  const AdventureActionDetail({
    required this.name,
    this.text = '',
    this.destinations = const [],
    this.kind = '',
  });

  factory AdventureActionDetail.fromJson(Map<String, dynamic> json) =>
      AdventureActionDetail(
        name: json['name']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
        kind: json['kind']?.toString() ?? '',
        destinations: [
          for (final d in json['destinations'] as List<dynamic>? ?? [])
            if (d is Map<String, dynamic> &&
                (d['name']?.toString() ?? '').isNotEmpty)
              AdventureDestination(
                name: d['name'].toString(),
                fare: d['fare']?.toString() ?? '',
              ),
        ],
      );

  final String name;
  final String text;

  /// 中身の種類（recovery・treatment・repair・shop・meal・gathering・travel・quest）。宣言の一覧に出ない行動は空。
  final String kind;
  final List<AdventureDestination> destinations;
}

/// 行き先のエリア。fare は料金の表示（「8ジルダ」など。無ければ空）。
class AdventureDestination {
  const AdventureDestination({
    required this.name,
    this.fare = '',
    this.value = '',
  });

  final String name;
  final String fare;

  /// 宣言の一覧の値。同じ行き先でも、払う通貨ごとに違う。一覧に無い行き先は空。
  final String value;
}

/// 食事セット効果1つ。施設の食事（代金を払って料理を選ぶ）と、レシピ不要のもの（持っている食べ物をまとめて食べる）。
class FoodSet {
  const FoodSet({
    required this.label,
    required this.name,
    this.requirement = '',
    this.effect = '',
    this.reason = '',
    this.facility = '',
  });

  factory FoodSet.fromJson(Map<String, dynamic> json) => FoodSet(
    label: json['label']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    requirement: json['requirement']?.toString() ?? '',
    effect: json['effect']?.toString() ?? '',
    reason: json['reason']?.toString() ?? '',
    facility: json['facility']?.toString() ?? '',
  );

  /// 宣言する行動の名前。
  final String label;
  final String name;

  /// 必要な食べ物の種類と、合計グレード。
  final String requirement;
  final String effect;

  /// 今は選べない理由。選べるなら空。
  final String reason;

  /// 施設の食事なら、その施設の名前。持っている食べ物で受けるものは空。
  final String facility;

  bool get available => reason.isEmpty;

  /// [facility] の窓（空なら、持っている食べ物で受けるものだけ）に、今選べるセット効果があるか。
  static bool anyAvailable(Iterable<FoodSet> sets, [String facility = '']) =>
      sets.any(
        (s) => s.available && (s.facility.isEmpty || s.facility == facility),
      );

  /// どれも選べないときに、入口のボタンに出す文。理由がどれも同じなら（1日1回を使い切ったなど）、その理由。
  static String blockedNote(Iterable<FoodSet> sets) {
    final reasons = {for (final s in sets) s.reason};
    return reasons.length == 1 && reasons.first.isNotEmpty
        ? reasons.first
        : '今選べるセット効果はありません';
  }
}

/// 宣言できる手段のまとまり（宿泊・お店・進行・移動・採取・捕獲・スキル）。
enum AdventureChoiceKind {
  lodging,
  shop,
  progress,
  travel,
  gathering,
  capture,
  quest,
  skill,
  item,
  recipe,
  foodSet,
}

/// 宣言できる手段の1つ。value は ?s に渡す番号。
class AdventureChoice {
  const AdventureChoice({
    required this.value,
    required this.title,
    this.price,
    this.unit = 'ジルダ',
  });

  final String value;
  final String title;

  /// 料金。無料なら null。
  final int? price;

  /// 料金の通貨（ジルダのほかは、所有品のアイテムで払う。フィファナは《フィファナ霊貨》）。
  /// アイテムで払う対価は「個の《鳥肉》」。
  final String unit;

  /// 《》で書かれたアイテムを渡して払うか。
  bool get paysItem => price != null && unit.endsWith('》');
}

/// 同じ種類・同じ施設の手段をまとめたもの。
class AdventureChoiceGroup {
  const AdventureChoiceGroup({
    required this.kind,
    required this.title,
    required this.choices,
  });

  final AdventureChoiceKind kind;

  /// 見出し（お店はその施設の名前）。
  final String title;
  final List<AdventureChoice> choices;
}

final _price = RegExp(
  r'（(\d+)('
  '$feeUnitPattern'
  r')）$',
);

/// アイテムで払う対価（「（《鳥肉》×3）」）。
final _itemPrice = RegExp(r'（(《[^《》]+》)×(\d+)）$');

/// 宣言の一覧を、種類（と施設）ごとにまとめる。並びは宿泊・お店・進行・採取・捕獲・スキルの順。
/// 名前の頭（「宿泊・酒場宿」「購入・市場・ポーション×1」「進行・…」「採取…」「捕獲・…」）で見分け、
/// 料金の付いたほかの名前（「ヒーリング・癒術師の家（12フィファナ）」）は、その施設のまとまりに出す。
/// それ以外はスキルとする。
/// [items] は、持っているアイテムの使用に当たる名前（「アイテム」にまとめる）。
List<AdventureChoiceGroup> groupAdventureChoices(
  List<BattleChoice> choices, {
  Set<String> items = const {},
}) {
  final groups = <(AdventureChoiceKind, String), List<AdventureChoice>>{};
  for (final c in choices) {
    final (label, price, unit) = _splitPrice(c.label);
    final parts = label.split('・');
    final (kind, title, name) = switch (parts.first) {
      '宿泊' when parts.length >= 2 => (
        AdventureChoiceKind.lodging,
        '宿泊',
        '${parts.sublist(1).join('・')}に泊まる',
      ),
      '購入' when parts.length >= 3 => (
        AdventureChoiceKind.shop,
        parts[1],
        parts.sublist(2).join('・'),
      ),
      // 「交換・港・フィファナ霊貨×3」は、その施設のまとまりに「フィファナ霊貨×3に交換」で出す
      '交換' when parts.length >= 3 => (
        AdventureChoiceKind.shop,
        parts[1],
        '${parts.sublist(2).join('・')}に交換',
      ),
      '進行' when parts.length >= 2 => (
        AdventureChoiceKind.progress,
        '進行',
        parts.sublist(1).join('・'),
      ),
      // 「ボス戦・リヘンイェダンジョン-最奥の間-」は、進行のまとまりに「ボスと戦う（…）」で出す
      'ボス戦' when parts.length >= 2 => (
        AdventureChoiceKind.progress,
        '進行',
        'ボスと戦う（${parts.sublist(1).join('・')}）',
      ),
      // 「移動しなおす・セーム平原」は、進行ロールを達成したあとに同じエリアをもう一度探索する手段
      '移動しなおす' when parts.length >= 2 => (
        AdventureChoiceKind.progress,
        '進行',
        'もう一度探索する（${parts.sublist(1).join('・')}へ移動しなおす）',
      ),
      // 「治療・聖堂」は、その施設のまとまりに「治療を受ける」で出す
      '治療' when parts.length >= 2 => (
        AdventureChoiceKind.shop,
        parts.sublist(1).join('・'),
        '治療を受ける',
      ),
      // 「食事・酒場宿・旅のランチ」は、その施設のまとまりに「旅のランチを食べる」で出す
      // （選ぶと、料理を1品ずつ選ぶ案内に進む。代金は選んだ料理で決まる）
      '食事' when parts.length >= 3 => (
        AdventureChoiceKind.shop,
        parts[1],
        '${parts.sublist(2).join('・')}を食べる',
      ),
      // 「修理・鍛冶屋・鉄の剣」は、その施設のまとまりに「鉄の剣を修理」で出す
      '修理' when parts.length >= 3 => (
        AdventureChoiceKind.shop,
        parts[1],
        '${parts.sublist(2).join('・')}を修理',
      ),
      // 「移動・港・ルケルケ島」は「ルケルケ島へ（港）」にする
      '移動' when parts.length >= 3 => (
        AdventureChoiceKind.travel,
        '移動',
        '${parts.sublist(2).join('・')}へ（${parts[1]}）',
      ),
      '捕獲' when parts.length >= 2 => (
        AdventureChoiceKind.capture,
        '捕獲',
        parts.sublist(1).join('・'),
      ),
      // 「特殊行動・まだ温かい遺体」は、採取と同じ並びに「特殊行動」でまとめる
      '特殊行動' when parts.length >= 2 => (
        AdventureChoiceKind.gathering,
        '特殊行動',
        parts.sublist(1).join('・'),
      ),
      // 受注は施設のボタンから宣言する。納品・達成（討伐などの報酬の受け取り）・特別報酬の選択・放棄は、ここにまとめる
      'クエスト納品' || 'クエスト達成' || 'クエスト報酬' || 'クエスト放棄' when parts.length >= 2 => (
        AdventureChoiceKind.quest,
        parts.first,
        parts.sublist(1).join('・'),
      ),
      _ when label.startsWith('採取') => (
        AdventureChoiceKind.gathering,
        '採取',
        // 「採取・浜辺の貝殻」は見出しと重ならないよう「浜辺の貝殻」にする
        parts.length >= 2 && parts.first == '採取'
            ? parts.sublist(1).join('・')
            : label,
      ),
      _ when items.contains(c.value) => (
        AdventureChoiceKind.item,
        'アイテム',
        label,
      ),
      _ when price != null && parts.length >= 2 => (
        AdventureChoiceKind.shop,
        parts[1],
        [parts.first, ...parts.sublist(2)].join('・'),
      ),
      _ => (AdventureChoiceKind.skill, 'スキル', label),
    };
    groups
        .putIfAbsent((kind, title), () => [])
        .add(
          AdventureChoice(
            value: c.value,
            title: name,
            price: price,
            unit: unit,
          ),
        );
  }
  final entries = groups.entries.toList();
  // 種類の順に並べる（同じ種類の中は、届いた順のまま）
  final order = {for (final (i, e) in entries.indexed) e.key: i};
  entries.sort((a, b) {
    final byKind = a.key.$1.index.compareTo(b.key.$1.index);
    return byKind != 0 ? byKind : order[a.key]!.compareTo(order[b.key]!);
  });
  return [
    for (final e in entries)
      AdventureChoiceGroup(kind: e.key.$1, title: e.key.$2, choices: e.value),
  ];
}

/// 今は振れない進行ロールの理由（達成済みなど）。どれか振れるなら空。
/// [unavailable] は Bot が送った、宣言できない理由。
String progressBlockedReason(
  List<BattleChoice> choices,
  Map<String, String> unavailable,
) {
  const head = '進行・';
  if (choices.any((c) => c.label.startsWith(head))) return '';
  return unavailable.entries
          .where((e) => e.key.startsWith(head))
          .firstOrNull
          ?.value
          .trim() ??
      '';
}

/// まだ報酬を受け取れない受注中のクエスト。label は宣言の名前（「クエスト納品・名前」「クエスト達成・名前」）。
typedef BlockedQuest = ({String label, String name, String reason});

/// まだ報酬を受け取れない（納品できない）受注中のクエスト。[unavailable] は Bot が送った、宣言できない理由。
List<BlockedQuest> blockedQuests(Map<String, String> unavailable) => [
  for (final e in unavailable.entries)
    for (final head in const ['クエスト納品・', 'クエスト達成・'])
      if (e.key.startsWith(head))
        (label: e.key, name: e.key.substring(head.length), reason: e.value),
];

/// 宣言の一覧にある、[facility] から [destination] への移動（「移動・施設・行き先（料金）」）。無ければ null。
/// 施設の名前の無い区画の行き先は、Bot がエリアの名前で出すので、[area] を渡せばその名前でも探す。
AdventureChoice? travelChoiceFor(
  List<BattleChoice> choices, {
  required String facility,
  required String destination,
  String? area,
}) {
  AdventureChoice? byArea;
  for (final c in choices) {
    final own = _travelFrom(c, facility);
    if (own != null && own.destination == destination) {
      return AdventureChoice(
        value: c.value,
        title: destination,
        price: own.price,
      );
    }
    final wide = area == null ? null : _travelFrom(c, area);
    if (wide != null && wide.destination == destination) {
      byArea ??= AdventureChoice(
        value: c.value,
        title: destination,
        price: wide.price,
      );
    }
  }
  return byArea;
}

/// 宣言の一覧にある、[facility] からの移動の行き先（料金つき）。
/// 施設の名前の無い区画の行き先（Bot はエリアの名前で出す）は、[known] にある行き先か、[facility] がエリアそのものなら含める。
List<AdventureDestination> travelDestinationsFor(
  List<BattleChoice> choices, {
  required String facility,
  required String area,
  Iterable<String> known = const [],
}) {
  final knownSet = known.toSet();
  final result = <String, AdventureDestination>{};
  for (final c in choices) {
    var t = _travelFrom(c, facility);
    if (t == null && facility != area) {
      final wide = _travelFrom(c, area);
      if (wide != null && knownSet.contains(wide.destination)) t = wide;
    }
    if (t == null) continue;
    final (:destination, :price, :unit) = t;
    // どちらかの通貨で払える行き先は、払い方ごとに出す
    final fare = price == null ? '' : '$price$unit';
    result.putIfAbsent(
      '$destination\n$fare',
      () => AdventureDestination(name: destination, fare: fare, value: c.value),
    );
  }
  return result.values.toList();
}

/// 選択肢の名前から、うしろの料金「（100ジルダ）」を切り離す。料金が無ければ price は null。
(String label, int? price, String unit) _splitPrice(String raw) {
  final label = raw.trim();
  final item = _itemPrice.firstMatch(label);
  if (item != null) {
    return (
      label.substring(0, item.start),
      int.tryParse(item.group(2)!),
      '個の${item.group(1)}',
    );
  }
  final m = _price.firstMatch(label);
  if (m == null) return (label, null, 'ジルダ');
  return (label.substring(0, m.start), int.tryParse(m.group(1)!), m.group(2)!);
}

/// 「移動・[facility]・行き先（料金）」なら、行き先と料金（とその通貨）。[facility] からの移動でなければ null。
({String destination, int? price, String unit})? _travelFrom(
  BattleChoice c,
  String facility,
) {
  final (label, price, unit) = _splitPrice(c.label);
  final head = '移動・$facility・';
  if (facility.isEmpty || !label.startsWith(head)) return null;
  final destination = label.substring(head.length);
  if (destination.isEmpty) return null;
  return (destination: destination, price: price, unit: unit);
}

/// 行き先を選ぶ行動（「行き先」「行き先（馬車）」「帰り道」など）か。
/// エリアのデータには「行先」と書かれたもの（郊外など）もあるので、それも行き先として扱う。
bool isTravelAction(String action) {
  final a = action.trim();
  return a.startsWith('行き先') || a.startsWith('行先') || a == '帰り道';
}

/// よくある行動の名前と、中身の種類。Bot が種類を送ってこないとき（中身を読めない・古い Bot）だけ使う。
const _namedServices = {
  '宿泊': 'recovery',
  '購入': 'shop',
  '採取': 'gathering',
  '修理': 'repair',
  '治療': 'treatment',
  '食事': 'meal',
  '特殊行動': 'gathering',
};

/// 行動の説明に「進行ロール達成後」の宣言条件があるか。
bool needsProgressRoll(String detail) => detail.contains('進行ロール達成後');

/// 行き先へ今は移動できない理由（宣言できることの一覧にその移動が無いとき）。
/// Bot が送った理由（[unavailable]）を先に、無ければ行動の説明の移動条件から作る。
String travelBlockedReason(String detail, {String? unavailable}) {
  if (unavailable != null && unavailable.trim().isNotEmpty) {
    return unavailable.trim();
  }
  if (needsProgressRoll(detail)) {
    return 'このエリアの進行ロールをすべて終えると移動できます。先に進行ロールを宣言してください。';
  }
  if (detail.contains('ボス討伐後')) return 'このエリアのボスを討伐すると移動できます。';
  if (detail.contains('ボスエンカウント後')) {
    return 'このエリアでボスと遭遇すると移動できます。';
  }
  return '移動の条件を満たしていないか、自動では扱えない行き先です。';
}

/// 施設の行動が、今は宣言できない理由（宣言できることの一覧に無いとき）。
/// 説明の宣言条件と、Bot が送った理由（[unavailable] はその施設の行動の理由、[message] は全体の理由）から作る。
String facilityBlockedReason(
  String detail, {
  String message = '',
  String? unavailable,
}) {
  // 理由が届いている行動は、進行ロールなどの条件は満たしている
  if (unavailable != null && unavailable.trim().isNotEmpty) {
    return unavailable.trim();
  }
  if (needsProgressRoll(detail)) {
    return 'このエリアで進行ロールを達成すると宣言できます。先に進行ロールを宣言してください。'
        '（Bot を起動し直したときも、進行ロールからやり直しになります）';
  }
  if (message.trim().isNotEmpty) return message.trim();
  return '今は宣言できません（料金が足りない・条件を満たしていない、または自動では扱えない内容です）。';
}

/// Bot が送った「今は宣言できない行動」（一覧の名前 → 理由）から、その施設の行動の理由を探す。
/// いくつもあれば、いちばん安いものの理由にする。無ければ null。
String? unavailableReasonForFacility(
  Map<String, String> unavailable, {
  required String facility,
  required String action,
  required String area,
  Iterable<String> facilities = const [],
}) {
  final matches = choicesForFacility(
    [
      for (final label in unavailable.keys)
        BattleChoice(value: label, label: label),
    ],
    facility: facility,
    action: action,
    area: area,
    facilities: facilities,
  );
  if (matches.isEmpty) return null;
  final cheapest = matches.reduce(
    (a, b) => (b.price ?? 0) < (a.price ?? 0) ? b : a,
  );
  final reason = unavailable[cheapest.value] ?? '';
  return matches.length == 1
      ? reason
      : 'いちばん安い「${cheapest.title}」も宣言できません。$reason';
}

/// Bot が送った「今は宣言できない行動」から、[facility] から [destination] への移動の理由を探す。無ければ null。
String? unavailableTravelReason(
  Map<String, String> unavailable, {
  required String facility,
  required String destination,
  String? area,
}) {
  final travel = travelChoiceFor(
    [
      for (final label in unavailable.keys)
        BattleChoice(value: label, label: label),
    ],
    facility: facility,
    destination: destination,
    area: area,
  );
  return travel == null ? null : unavailable[travel.value];
}

/// 施設の行動に当たる、宣言の一覧の手段（「行動・施設」か「行動・施設・対象」）。行動の名前は問わない。
/// [area] はエリアの名前（エリア全体の施設は、この名前で出している）、[facilities] はエリアの施設の名前。
List<AdventureChoice> choicesForFacility(
  List<BattleChoice> choices, {
  required String facility,
  required String action,
  required String area,
  Iterable<String> facilities = const [],
}) {
  final result = <AdventureChoice>[];
  for (final c in choices) {
    final (label, price, unit) = _splitPrice(c.label);
    if (action.isEmpty || !label.startsWith('$action・')) continue;
    final rest = label.substring(action.length + 1);
    String? title;
    if (rest == facility) {
      title = action == '宿泊' ? '$facilityに泊まる' : '$facilityで$actionを受ける';
    } else if (rest.startsWith('$facility・')) {
      title = rest.substring(facility.length + 1);
    } else if (facility == area &&
        !facilities.any((f) => rest == f || rest.startsWith('$f・'))) {
      // エリア全体の採取（施設の名前が付かない）
      title = rest;
    }
    if (title != null) {
      result.add(
        AdventureChoice(value: c.value, title: title, price: price, unit: unit),
      );
    }
  }
  return result;
}

/// 一度に購入できる数の上限（Bot と同じ）。
const maxPurchaseQuantity = 99;

/// 宣言の一覧の名前が購入か（「購入・市場・ポーション×1（6ジルダ）」）。
bool isPurchaseLabel(String label) => label.trim().startsWith('購入・');

/// 購入の宣言で、1回に買える数（「購入・道具屋・土×4（1ジルダ）」なら4）。書いてなければ1。
int purchasePack(String label) => int.parse(
  RegExp(r'×(\d+)(?=（[^（）]*）$|$)').firstMatch(label.trim())?.group(1) ?? '1',
);

/// 適用された交換のレート。[row] は両側（「《ジルダ銅貨》×2：《フィファナ霊貨》×3」）、
/// [basis] はそのレートになった理由（「【宣言条件】…」と「【自身の種族】…」）。
class ExchangeRate {
  const ExchangeRate({required this.row, this.basis = ''});

  /// Bot が送ったレート。交換でなければ null。
  static ExchangeRate? fromJson(Object? json) => json is Map<String, dynamic>
      ? ExchangeRate(
          row: json['row']?.toString() ?? '',
          basis: json['basis']?.toString() ?? '',
        )
      : null;

  final String row;
  final String basis;

  /// 窓に出す文章。同じ理由のレートは、理由を1回だけ書いて並べる。レートが無ければ空。
  static String describe(Iterable<ExchangeRate> rates) {
    final byBasis = <String, Set<String>>{};
    for (final r in rates) {
      byBasis.putIfAbsent(r.basis, () => {}).add(r.row);
    }
    return [
      for (final MapEntry(key: basis, value: rows) in byBasis.entries)
        [
          // 見出しの行の端にはコピーのボタンが重なるので、レートは次の行から書く
          '【適用レート】\n${rows.join('\n')}',
          if (basis.isNotEmpty) basis,
        ].join('\n'),
    ].join('\n\n');
  }
}

/// 施設の行動が交換か（渡すアイテムと受け取るアイテムを選ぶ。購入と違い、どちら向きにも交換できる）。
bool isExchangeAction(String action) => action.contains('交換');

/// 宣言の一覧の名前が交換か（「交換・港・フィファナ霊貨×3（2ジルダ）」）。
bool isExchangeLabel(String label) =>
    isExchangeAction(label.trim().split('・').first);

/// 続けて製作できる回数の上限。
const maxCraftCount = 10;

/// レシピ書の入口の値（宣言の一覧で、レシピ書を選んだことを表す）。[parent] は製作の行動の名前。
String recipeBookValue(String parent, String book) =>
    'recipe\u0000$parent\u0000$book';

/// [value] がレシピ書の入口なら、（製作の行動の名前, レシピ書の名前）。違えば null。
(String, String)? readRecipeBookValue(String value) {
  final parts = value.split('\u0000');
  return parts.length == 3 && parts[0] == 'recipe'
      ? (parts[1], parts[2])
      : null;
}

/// 購入の品の名前（「ポーション×1」→「ポーション」）。
String purchaseItemName(String title) =>
    title.replaceFirst(RegExp(r'×\d+$'), '').trim();

/// 宣言の一覧の名前が採取か（「採取・浜辺の貝殻」「採取（…）」など）。
bool isGatheringLabel(String label) => label.trim().startsWith('採取');

/// 続けて採取できる回数の上限（今日の残り回数）。サーバーが数えていなければ、1日の上限まで。
int maxGatherCount(int? left, int limit) => (left ?? limit).clamp(0, limit);

/// 採取の名前の、見出しを外した部分（「採取・浜辺の貝殻（…）」→「浜辺の貝殻」）。
String gatheringTitle(String label) {
  var text = label.trim();
  final m = _price.firstMatch(text);
  if (m != null) text = text.substring(0, m.start);
  if (text.startsWith('採取・')) text = text.substring('採取・'.length);
  return text.isEmpty ? label : text;
}
