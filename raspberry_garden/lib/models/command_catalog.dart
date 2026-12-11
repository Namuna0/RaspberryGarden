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

/// チャットの「コマンド」一覧の中身。
const chatCommandCatalog = <CommandCategory>[
  CommandCategory('キャラクター', [
    CommandEntry(
      label: '装備ページ',
      command: '?set eqppage',
      description: '装備を表示するページを選ぶ',
      choices: pageChoices,
    ),
    CommandEntry(
      label: '所有品ページ',
      command: '?set stgpage',
      description: '所有品を表示するページを選ぶ',
      choices: pageChoices,
    ),
  ]),
  CommandCategory('探索・戦闘', [
    CommandEntry(
      label: '探索を始める',
      command: '?enc',
      description: 'エリアの進行表を振って遭遇する',
      needsText: true,
    ),
    CommandEntry(label: '参加', command: '?add party', description: '戦闘に参加する'),
    CommandEntry(
      label: '戦闘開始',
      command: '?battle start',
      description: '参加者がそろったら戦闘を始める',
    ),
    CommandEntry(label: '行動宣言', command: '?dec', description: '使えるスキルを一覧で出す'),
    CommandEntry(
      label: '行動終了',
      command: '?end',
      description: 'このキャラクターの行動を終える',
    ),
    CommandEntry(label: 'ドロップ', command: '?drop', description: '戦闘で得た品を見る'),
    CommandEntry(
      label: '戦闘の状態',
      command: '?battle status',
      description: '今の状況を確かめる',
    ),
  ]),
  CommandCategory('データ', [
    CommandEntry(
      label: 'データを探す',
      command: '?show data',
      description: '名前でデータを開く',
      needsText: true,
    ),
  ]),
];
