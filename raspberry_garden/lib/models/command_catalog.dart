// チャットの「コマンド」一覧に出すコマンド。ボタンで送れるように、書き方はボットが受け付ける形と同じにする。

/// 一覧の1つのコマンド。
class CommandEntry {
  const CommandEntry({
    required this.label,
    required this.command,
    required this.description,
    this.choices = const [],
    this.needsText = false,
  });

  /// ボタンの名前（例：装備ページ）。
  final String label;

  /// コマンドの頭（例：?set eqppage）。
  final String command;

  /// 何をするかの短い説明。
  final String description;

  /// 続けて押す値（例：ページ番号）。あるときは、押すと「コマンド 値」を送る。
  final List<String> choices;

  /// 名前などを続けて打つ。あるときは、押すと入力欄に「コマンド 」を入れる。
  final bool needsText;
}

/// 一覧の分類（見出し）。
class CommandCategory {
  const CommandCategory(this.title, this.entries);

  final String title;
  final List<CommandEntry> entries;
}

/// ページ番号の選択肢（装備・所有品のページ）。
const pageChoices = ['1', '2', '3', '4', '5', '6', '7', '8', '9'];

/// 名前などを続けて打つコマンド（押すと入力欄に頭を入れる）。
CommandEntry _typed(String label, String command, String description) =>
    CommandEntry(label: label, command: command, description: description, needsText: true);

/// 値を選ぶコマンド（押すと番号を並べる）。
CommandEntry _paged(String label, String command, String description) =>
    CommandEntry(label: label, command: command, description: description, choices: pageChoices);

/// そのまま送るコマンド（値は要らない）。
CommandEntry _plain(String label, String command, String description) =>
    CommandEntry(label: label, command: command, description: description);

/// 能力値（生命・精神…）と属性値（火・水…）の設定と、そのボーナス変動値。
final _abilities = <(String, String)>[
  ('生命', 'vit'), ('精神', 'pow'), ('筋力', 'str'), ('知力', 'int'), ('魔力', 'mag'),
  ('器用', 'dex'), ('敏捷', 'agi'), ('感知', 'sns'), ('魅力', 'app'), ('幸運', 'luk'),
];
final _elements = <(String, String)>[
  ('火属性', 'fire'), ('水属性', 'water'), ('風属性', 'wind'), ('電属性', 'electric'),
  ('冷属性', 'cold'), ('土属性', 'soil'), ('光属性', 'light'), ('闇属性', 'dark'),
];

/// チャットの「コマンド」一覧の中身。
final chatCommandCatalog = <CommandCategory>[
  CommandCategory('データベース', [
    _typed('テキストを表示', '?show data', 'テキスト名で表示する'),
    _typed('テキストを登録', '?set data', 'テキスト名と本文を登録する'),
    _typed('テキストを削除', '?remove data', 'テキスト名で削除する'),
    _typed('メールを表示', '?show mail', 'メール名で表示する'),
    _typed('メールを登録', '?set mail', 'メール名と本文を登録する'),
    _typed('メールを削除', '?remove mail', 'メール名で削除する'),
  ]),
  CommandCategory('キャラクター', [
    _typed('ログイン', '?login', 'キャラクター名でログインする'),
    _plain('ステータスを表示', '?show sta', 'キャラクターのステータスを表示する'),
    _typed('基本情報を設定', '?set sta', '種族・性別・ライフパス・バースプレイス'),
    for (final (label, code) in _abilities)
      _typed('$labelを設定', '?set $code', '能力値の$labelを設定（基礎・成長・ライフパス・クラス・称号・種族）'),
    for (final (label, code) in _elements)
      _typed('$labelを設定', '?set $code', '属性値の$labelを設定（基礎・称号・種族）'),
    _typed('レベルを更新', '?level', '増減値でレベルを変える'),
    _typed('経験値を更新', '?exp', '増減値で経験値を変える'),
    _typed('決意を更新', '?det', '増減値で決意を変える'),
    _typed('経験値と決意を更新', '?e&d', '増減値で経験値と決意を変える'),
    _typed('リソース倍率を設定', '?set resrate', 'HP・SP・SAN・MPの倍率と加算'),
    _typed('称号を追加', '?add sta 習得称号', '習得称号に名前を追加する'),
    _typed('リストに追加', '?add sta', '習得称号・習得クラス・設定クラス・習得特性・習得スキルに追加する'),
    _typed('リストから削除', '?remove sta', '習得称号・習得クラス・設定クラス・習得特性・習得スキルから削除する'),
    _typed('ディスティニースパイクを更新', '?sta ディスティニースパイク', 'ライフパス・特性・スキル・名前の増減個数'),
  ]),
  CommandCategory('所有品', [
    _plain('所有品を表示', '?show stg', 'キャラクターの所有品を表示する'),
    _paged('所有品を表示（ページ）', '?show stgp', '選んだページの所有品を表示する'),
    _typed('所有品を更新', '?stg', 'リスト名・アイテム名・増減個数（今のページ）'),
    _typed('所有品を更新（ページ）', '?stgp', 'ページ・リスト名・アイテム名・増減個数'),
    _typed('装備の耐久を更新', '?dur', 'アイテム名か部位名・増減耐久'),
    _typed('装備の耐久を更新（ページ）', '?durp', 'ページ・アイテム名・増減耐久'),
    _typed('装備の最大耐久を設定', '?set maxdur', 'アイテム名・最大耐久'),
    _typed('装備の最大耐久を設定（ページ）', '?set maxdurp', 'ページ・アイテム名・最大耐久'),
    _typed('所持金を更新', '?coin', '増減値'),
    _paged('所有品のページ', '?set page', '所有品を表示するページを選ぶ'),
    _paged('所有品ページ', '?set stgpage', '所有品を表示するページを選ぶ'),
  ]),
  CommandCategory('装備', [
    _plain('装備を表示', '?show eqp', 'キャラクターの装備を表示する'),
    _typed('装備を設定', '?set eqp', '右手・左手・頭・胴体・脚/足・アクセサリー1・2（空は「-」）'),
    _paged('装備ページ', '?set eqppage', '装備を表示するページを選ぶ'),
    _plain('リソースを表示', '?show res', 'HP・SP・SAN・MPを表示する'),
    _typed('リソースを設定', '?set res', 'HP・SP・SAN・MP'),
    _typed('装備のリソース倍率を設定', '?set eqprate', '倍率'),
    _typed('HPを更新', '?hp', '増減値'),
    _typed('SPを更新', '?sp', '増減値'),
    _typed('SANを更新', '?san', '増減値'),
    _typed('MPを更新', '?mp', '増減値'),
    _plain('能力値ボーナスを表示', '?show res bon', '能力値のボーナスを表示する'),
    _plain('属性値ボーナスを表示', '?show ele bon', '属性値のボーナスを表示する'),
    _typed('能力値ボーナスを設定', '?set res bon', '能力値のボーナスを順に設定する'),
    _typed('属性値ボーナスを設定', '?set ele bon', '属性値のボーナスを順に設定する'),
    for (final (label, code) in _abilities)
      _typed('$labelのボーナス変動値', '?set ${code}rate', '倍率と加算'),
    for (final (label, code) in _elements)
      _typed('$labelのボーナス変動値', '?set ${code}rate', '倍率と加算'),
    _typed('装備スキルを追加', '?add eqp 装備スキル', 'スキル名'),
    _typed('装備スキルを削除', '?remove eqp 装備スキル', 'スキル名'),
    _typed('バフを更新', '?buff', 'バフ名・増減個数'),
    _plain('バフをリセット', '?reset buff', 'バフをすべて消す'),
    _typed('現在位置を設定', '?set area', 'エリア名'),
    _typed('所持品を更新', '?inv', 'アイテム名・増減個数'),
    _typed('武器威力を登録', '?set wep', '武器威力のダイス'),
    _typed('武器威力を登録（2）', '?set wep2', '武器威力のダイス'),
    _typed('武器威力を登録（3）', '?set wep3', '武器威力のダイス'),
    _typed('メモを設定', '?set memo', '自由に書く'),
  ]),
  CommandCategory('探索・戦闘', [
    _typed('探索を始める', '?enc', 'エリアの進行表を振って遭遇する'),
    _plain('参加', '?add party', '戦闘に参加する'),
    _plain('戦闘開始', '?battle start', '参加者がそろったら戦闘を始める'),
    _plain('行動宣言', '?dec', '使えるスキルを一覧で出す'),
    _plain('行動終了', '?end', 'このキャラクターの行動を終える'),
    _plain('ドロップ', '?drop', '戦闘で得た品を見る'),
    _plain('戦闘の状態', '?battle status', '今の状況を確かめる'),
  ]),
];
