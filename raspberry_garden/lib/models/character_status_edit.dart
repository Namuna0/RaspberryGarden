// ステータスの画面の文章（?show sta・?show res と同じ内容）から、変えられる値を読み、
// 変えるときに送る既存のコマンド（?set sta・?level・?exp・?det・?add sta・?remove sta・
// ?sta ディスティニースパイク）の文章を作る。

/// 能力値の見出し。内訳は自動で求める値なので、押すと成長点の割り振りを開く。
const statusAbilityHeading = '能力値';

/// 基本の欄（?set sta 種族 性別 ライフパス1 ライフパス2 バースプレイス で変える）。名前は変えられない。
const statusBasicLabels = ['種族', '性別', 'ライフパス', 'バースプレイス'];

/// 成長の欄と、増減を送るコマンド。
const statusGrowthCommands = {'レベル': '?level', '経験値': '?exp', '決意': '?det'};

/// ?add sta・?remove sta で付け外しする一覧（設定クラスは、習得クラスから選ぶ別の窓）。
const statusLists = ['習得称号', '習得クラス', '習得特性', '習得スキル'];

/// ディスティニースパイクの見出し（?sta ディスティニースパイク 名前 増減個数）。
const statusSpike = 'ディスティニースパイク';

/// 文章の【ラベル】の値（同じ行の次の【まで）。無ければ null。
String? readStatusValue(String text, String label) {
  final m = RegExp('【${RegExp.escape(label)}】([^【\r\n]*)').firstMatch(text);
  return m?.group(1)?.trim();
}

/// 基本の欄を [種族, 性別, ライフパス1, ライフパス2, バースプレイス] で読む。
/// ライフパスは2つまでなので、無い所は空。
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
/// 選ばないライフパスの所は空ける（半角の空白が続く）。
String basicCommand(List<String> parts) => '?set sta ${parts.join(' ')}';

/// 増減で送るコマンド（?level・?exp・?det・?hp など）。今の値から新しい値への差を送る。
String deltaCommand(String command, int current, int target) =>
    '$command ${target - current}';

/// ?add sta 一覧 名前 ・ ?remove sta 一覧 名前
String statusListCommand(String list, String name, {required bool add}) =>
    '${add ? '?add' : '?remove'} sta $list $name';

/// ?sta ディスティニースパイク 名前 増減個数
String spikeCommand(String name, int amount) =>
    '?sta $statusSpike $name $amount';
