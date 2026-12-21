// 装備の欄と所有品の一覧を、ボットの文章から読む。画面のボタンが送るコマンドの文章もここで作る。

/// 装備の欄の名前。ボットの表示と「?set eqp」の並びは同じ。
const equipmentSlotLabels = [
  '右手',
  '左手',
  '頭',
  '胴体',
  '脚/足',
  'アクセサリー1',
  'アクセサリー2',
];

/// アイテムデータの装備部位（片手・両手・頭・アクセサリー など）で、[label] の欄に付けられるか。
/// 装備部位に書かれた欄にだけ付けられる。[slots] が null（データに無い）・空なら付けられない。
bool fitsEquipmentSlot(String label, List<String>? slots) {
  if (slots == null) return false;
  bool has(List<String> names) => slots.any(names.contains);
  return switch (label) {
    '右手' || '左手' => has(const ['片手', '両手', '右手', '左手']),
    'アクセサリー1' => has(const ['アクセサリー', 'アクセサリー1']),
    'アクセサリー2' => has(const ['アクセサリー', 'アクセサリー2']),
    _ => slots.contains(label),
  };
}

/// 所有品のリストの名前（「?stg リスト名」で使う）。
const storageListNames = ['装備', '貴重品', 'レシピ', '道具', '素材', '農業', 'ハウジング'];

/// 装備の文章（【右手】鉄剣, 【左手】 …）から、各欄の名前を読む。空の欄は空の文字。
List<String> readEquipmentSlots(String text) {
  final normalized = text.replaceAll('\r\n', '\n');
  return [
    for (final label in equipmentSlotLabels) _slotValue(normalized, label),
  ];
}

String _slotValue(String text, String label) {
  final m = RegExp('【${RegExp.escape(label)}】([^,\n]*)').firstMatch(text);
  return m == null ? '' : m.group(1)!.trim();
}

/// 所有品の文章から、●装備 の一覧の品の名前を読む（「鉄剣×1 10/10, 革鎧×2 5/5」の名前）。
/// 一覧が長くて行が分かれていても、次の●まで読む。
List<String> readEquipmentItems(String text) => {
  for (final entry in readListUnder(text, '装備'))
    if (readCountEntry(entry) case final item?) item.name,
}.toList();

/// 欄の名前に空白が無いか（コマンドは空白で区切るため、空白を含む名前は送れない）。
bool isPlainName(String name) =>
    name.isNotEmpty && !RegExp(r'\s').hasMatch(name);

/// 両手武器など、別の部位の装備が使っている欄に記載する名前。空きでも素手でもない。
/// 付け替えはサーバー（/api/character/equip）が装備部位から決めて記録する。
const multiSlotFiller = '複部位装備';

/// 所有品のアイテムを増減する「?stgp」の文章（ページ・リスト名・アイテム名・増減個数）。
String storageCommand(int page, String list, String item, int count) =>
    '?stgp $page $list $item $count';

/// 所有品のアイテムを、同じページの別のリストへ移すコマンド。
/// 先に移す先へ入れてから、もとのリストから同じ数を減らす（途中で送れなくなっても、アイテムを失わない）。
List<String> moveStorageCommands(
  int page,
  String from,
  String to,
  String item,
  int count,
) => [
  storageCommand(page, to, item, count),
  storageCommand(page, from, item, -count),
];

/// 装備の画面の所持品を増減する「?inv」の文章（アイテム名・増減個数）。キャラクターの今の装備ページに働く。
String carriedItemCommand(String item, int amount) => '?inv $item $amount';

/// 装備の文章の「●装備スキル」に付いているスキルの数。
int equippedSkillCount(String text) => readListUnder(
  text,
  '装備スキル',
).where((name) => isPlainName(name) && name != 'なし').length;

/// 文章の「●見出し」の下の一覧（「A, B, C」の行）を読む。次の●までの行をつなげる。見出しが無ければ空。
List<String> readListUnder(String text, String heading) {
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  final index = lines.indexWhere((line) => line.trim() == '●$heading');
  if (index < 0) return const [];
  final entries = <String>[];
  for (final line in lines.skip(index + 1)) {
    if (line.trim().startsWith('●')) break;
    for (final part in line.split(',')) {
      if (part.trim().isNotEmpty) entries.add(part.trim());
    }
  }
  return entries;
}

/// 一覧の要素（「薬草×3」「鉄剣×1 10/10」）の名前と数。形が違えば null。
({String name, int count})? readCountEntry(String entry) {
  final m = RegExp(r'^(.+?)×(\d+)').firstMatch(entry.trim());
  if (m == null) return null;
  return (name: m.group(1)!.trim(), count: int.parse(m.group(2)!));
}

/// 設定クラスの付け外し（?add sta 設定クラス 名前・?remove sta 設定クラス 名前）。
String appliedClassCommand(String name, {required bool add}) =>
    '${add ? '?add' : '?remove'} sta 設定クラス $name';

/// 装備スキルの付け外し（?add eqp 装備スキル 名前・?remove eqp 装備スキル 名前）。今のページに働く。
String equippedSkillCommand(String name, {required bool add}) =>
    '${add ? '?add' : '?remove'} eqp 装備スキル $name';
