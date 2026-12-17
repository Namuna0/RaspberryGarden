// ステータスの画面の文章（?show sta・?show res と同じ内容）から、変えられる値を読み、
// 変えるときに送る既存のコマンド（?set sta・?set vit・?set fire・?set resrate・?level・?exp・?det・
// ?add sta・?remove sta・?sta ディスティニースパイク・?hp など）の文章を作る。

/// 能力値の名前と「?set 〇〇」のコード（ボットの表示の並び）。
const statusAbilities = <(String, String)>[
  ('生命', 'vit'),
  ('精神', 'pow'),
  ('筋力', 'str'),
  ('知力', 'int'),
  ('魔力', 'mag'),
  ('器用', 'dex'),
  ('敏捷', 'agi'),
  ('感知', 'sns'),
  ('魅力', 'app'),
  ('幸運', 'luk'),
];

/// 属性値の名前と「?set 〇〇」のコード。
const statusElements = <(String, String)>[
  ('火属性', 'fire'),
  ('水属性', 'water'),
  ('風属性', 'wind'),
  ('電属性', 'electric'),
  ('冷属性', 'cold'),
  ('土属性', 'soil'),
  ('光属性', 'light'),
  ('闇属性', 'dark'),
];

/// 基本の欄（?set sta 種族 性別 ライフパス1 ライフパス2 バースプレイス で変える）。名前は変えられない。
const statusBasicLabels = ['種族', '性別', 'ライフパス', 'バースプレイス'];

/// 成長の欄と、増減を送るコマンド。
const statusGrowthCommands = {'レベル': '?level', '経験値': '?exp', '決意': '?det'};

/// リソースの最大値の欄（?set resrate 倍率4つ 加算4つ で変える）。
const statusResourceMaxLabels = ['HP最大値', 'SP最大値', 'SAN最大値', 'MP最大値'];

/// 今のリソースの欄（リソースの画面の【HP】50/50）と、増減を送るコマンド。
const statusResourceCommands = {
  'HP': '?hp',
  'SP': '?sp',
  'SAN': '?san',
  'MP': '?mp',
};

/// ?add sta・?remove sta で付け外しする一覧（設定クラスは、習得クラスから選ぶ別の窓）。
const statusLists = ['習得称号', '習得クラス', '習得特性', '習得スキル'];

/// ディスティニースパイクの見出し（?sta ディスティニースパイク 名前 増減個数）。
const statusSpike = 'ディスティニースパイク';

/// 能力値・属性値の「?set」のコード。無い名前は null。
String? statusAbilityCode(String label) => _code(statusAbilities, label);
String? statusElementCode(String label) => _code(statusElements, label);

String? _code(List<(String, String)> list, String label) {
  for (final (name, code) in list) {
    if (name == label) return code;
  }
  return null;
}

/// 文章の【ラベル】の値（同じ行の次の【まで）。無ければ null。
String? readStatusValue(String text, String label) {
  final m = RegExp('【${RegExp.escape(label)}】([^【\r\n]*)').firstMatch(text);
  return m?.group(1)?.trim();
}

/// 能力値の内訳（「66((基礎60+成長0+ライフパス0+クラス0+称号0)×種族1.1)」）を
/// [基礎, 成長, ライフパス, クラス, 称号, 種族倍率] の文字で読む。形が違えば null。
List<String>? readAbilityParts(String value) {
  final m = RegExp(
    r'基礎(-?\d+)\+成長(-?\d+)\+ライフパス(-?\d+)\+クラス(-?\d+)\+称号(-?\d+)\)×種族([-\d.]+)',
  ).firstMatch(value);
  if (m == null) return null;
  return [for (var i = 1; i <= 6; i++) m.group(i)!];
}

/// 属性値の内訳（「50((基礎50+称号0)×種族1)」）を [基礎, 称号, 種族倍率] で読む。
List<String>? readElementParts(String value) {
  final m = RegExp(r'基礎(-?\d+)\+称号(-?\d+)\)×種族([-\d.]+)').firstMatch(value);
  if (m == null) return null;
  return [for (var i = 1; i <= 3; i++) m.group(i)!];
}

/// リソースの最大値の倍率と加算（「660(660×1+0)」の 1 と 0）を、HP・SP・SAN・MP の順の
/// [HP倍率, SP倍率, SAN倍率, MP倍率, HP加算, SP加算, SAN加算, MP加算] で読む。欠けていれば null。
List<String>? readResourceRates(String text) {
  final rates = <String>[];
  final adds = <String>[];
  for (final label in statusResourceMaxLabels) {
    final m = RegExp(
      r'\(-?\d+×([-\d.]+)\+(-?\d+)\)',
    ).firstMatch(readStatusValue(text, label) ?? '');
    if (m == null) return null;
    rates.add(m.group(1)!);
    adds.add(m.group(2)!);
  }
  return [...rates, ...adds];
}

/// 基本の欄を [種族, 性別, ライフパス1, ライフパス2, バースプレイス] で読む。
List<String> readBasicParts(String text) {
  final lifePaths = (readStatusValue(text, 'ライフパス') ?? '')
      .split(',')
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();
  return [
    readStatusValue(text, '種族') ?? '',
    readStatusValue(text, '性別') ?? '',
    lifePaths.isNotEmpty ? lifePaths[0] : '',
    lifePaths.length > 1 ? lifePaths[1] : '',
    readStatusValue(text, 'バースプレイス') ?? '',
  ];
}

/// 値の先頭の整数（「50/50」の 50、「30」の 30）。無ければ null。
int? readLeadingInt(String value) =>
    int.tryParse(RegExp(r'^-?\d+').firstMatch(value.trim())?.group(0) ?? '');

/// ディスティニースパイクの要素の名前と個数。ボットは 1 個を「名前2nd」、2 個を「名前3rd」、
/// 3 個からは「名前3th」「名前4th」…（個数そのまま）と書く。
({String name, int count})? readSpikeEntry(String entry) {
  final m = RegExp(r'^(.+?)(\d+)(nd|rd|th)$').firstMatch(entry.trim());
  if (m == null) return null;
  final count = switch (m.group(3)) {
    'nd' => 1,
    'rd' => 2,
    _ => int.parse(m.group(2)!),
  };
  return (name: m.group(1)!, count: count);
}

/// ?set sta 種族 性別 ライフパス1 ライフパス2 バースプレイス
String basicCommand(List<String> parts) => '?set sta ${parts.join(' ')}';

/// ?set vit 基礎 成長 ライフパス クラス 称号 種族倍率
String abilityCommand(String code, List<String> parts) =>
    '?set $code ${parts.join(' ')}';

/// ?set fire 基礎 称号 種族倍率
String elementCommand(String code, List<String> parts) =>
    '?set $code ${parts.join(' ')}';

/// ?set resrate HP倍率 SP倍率 SAN倍率 MP倍率 HP加算 SP加算 SAN加算 MP加算
String resourceRateCommand(List<String> parts) =>
    '?set resrate ${parts.join(' ')}';

/// 増減で送るコマンド（?level・?exp・?det・?hp など）。今の値から新しい値への差を送る。
String deltaCommand(String command, int current, int target) =>
    '$command ${target - current}';

/// ?add sta 一覧 名前 ・ ?remove sta 一覧 名前
String statusListCommand(String list, String name, {required bool add}) =>
    '${add ? '?add' : '?remove'} sta $list $name';

/// ?sta ディスティニースパイク 名前 増減個数
String spikeCommand(String name, int amount) =>
    '?sta $statusSpike $name $amount';

/// 日ごとの特殊ステートの見出し（宿回数・クエスト回数・行動不能）。
const statusDailyHeading = '特殊ステート';

/// 特殊ステートの回数のラベル → 増減のコマンド（?inn・?quest 増減回数。残りの回数が増減する）。
const statusDailyCommands = {'宿回数': '?inn', 'クエスト回数': '?quest'};

/// 特殊ステートの行動不能のラベル（?down on・?down off）。
const statusDown = '行動不能';

/// 「残り2/3」の残りの回数。
int? readRemaining(String value) =>
    int.tryParse(RegExp(r'残り(-?\d+)').firstMatch(value)?.group(1) ?? '');

/// 行動不能か（「なし」でなければ行動不能）。
bool readDown(String value) => value.trim().isNotEmpty && value.trim() != 'なし';

/// ?down on ・ ?down off
String downCommand(bool on) => '?down ${on ? 'on' : 'off'}';
