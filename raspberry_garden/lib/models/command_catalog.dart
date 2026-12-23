// チャットの「コマンド」一覧に出すコマンド。ボタンで送れるように、書き方はボットが受け付ける形と同じにする。

/// 押したときに何をするか。
enum CommandAction {
  /// そのまま送る。
  send,

  /// 続けて値（ページ番号など）を選んで送る。
  choose,

  /// 入力欄に頭（「?set data 」など）を入れて、続きを打つ。
  fill,

  /// 入力欄の今の位置に書き足す（ダイスの書き方など）。
  insert,

  /// 複数のコマンドを1行ずつ書く窓を開き、改行でつないで送る（?chain）。
  chain,
}

/// 一覧の1つのコマンド。
class CommandEntry {
  const CommandEntry({
    required this.label,
    required this.command,
    required this.description,
    this.usage = '',
    this.action = CommandAction.send,
    this.choices = const [],
  });

  /// ボタンの名前（例：装備ページ）。
  final String label;

  /// コマンドの頭（例：?set eqppage）。insert のときは書き足す文字。
  final String command;

  /// 何をするかの短い説明。
  final String description;

  /// 書き方（例：?set data [テキスト名] [テキスト]）。空なら出さない。
  final String usage;

  final CommandAction action;

  /// 続けて押す値（例：ページ番号）。choose のときに使う。
  final List<String> choices;

  /// 探すときに見る文字。
  String get searchText => '$label $command $description $usage';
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
CommandEntry _typed(
  String label,
  String command,
  String description, [
  String usage = '',
]) => CommandEntry(
  label: label,
  command: command,
  description: description,
  usage: usage,
  action: CommandAction.fill,
);

/// 値を選ぶコマンド（押すと番号を並べる）。
CommandEntry _paged(String label, String command, String description) =>
    CommandEntry(
      label: label,
      command: command,
      description: description,
      usage: '$command [ページ番号]',
      action: CommandAction.choose,
      choices: pageChoices,
    );

/// そのまま送るコマンド（値は要らない）。
CommandEntry _plain(String label, String command, String description) =>
    CommandEntry(label: label, command: command, description: description);

/// 入力欄に書き足すもの（ダイスの書き方）。
CommandEntry _syntax(String label, String text, String description) =>
    CommandEntry(
      label: label,
      command: text,
      description: description,
      action: CommandAction.insert,
    );

/// 能力値（生命・精神…）と属性値（火・水…）。
final _abilities = <(String, String)>[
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
final _elements = <(String, String)>[
  ('火属性', 'fire'),
  ('水属性', 'water'),
  ('風属性', 'wind'),
  ('電属性', 'electric'),
  ('冷属性', 'cold'),
  ('土属性', 'soil'),
  ('光属性', 'light'),
  ('闇属性', 'dark'),
];

/// ダイスの書き方での属性Bの別名（闇だけ drkB）。
String _elementAlias(String code) => code == 'dark' ? 'drk' : code;

/// チャットの「コマンド」一覧の中身。
final chatCommandCatalog = <CommandCategory>[
  CommandCategory('便利機能', [
    const CommandEntry(
      label: 'コマンドをつなげる',
      command: '?chain',
      description: '複数のコマンドを1行ずつ書いて、まとめて送る',
      usage: '?chain\n[コマンド文1]\n[コマンド文2]\n…',
      action: CommandAction.chain,
    ),
    _typed('コメントを表示', '?comment', 'コメントを表示する', '?comment [テキスト]'),
  ]),
  CommandCategory('データベース', [
    _typed('テキストを表示', '?show data', 'テキストを表示する', '?show data [テキスト名]'),
    _typed('テキストを登録', '?set data', 'テキストを登録する', '?set data [テキスト名] [テキスト]'),
    _typed('テキストを削除', '?remove data', 'テキストを削除する', '?remove data [テキスト名]'),
    _typed('メールを表示', '?show mail', 'メールを表示する', '?show mail [テキスト名]'),
    _typed('メールを登録', '?set mail', 'メールを登録する', '?set mail [テキスト名] [テキスト]'),
    _typed('メールを削除', '?remove mail', 'メールを削除する', '?remove mail [テキスト名]'),
  ]),
  CommandCategory('キャラクター', [
    _typed(
      'ログイン',
      '?login',
      'キャラクター名でログインする（新しく作るときは /create_character、パスワードがあるときは /login）',
      '?login [キャラクター名]',
    ),
    _plain('ステータスを表示', '?show sta', 'キャラクターのステータスを表示する'),
    _plain('特殊ステートを表示', '?show apsta', '宿回数・クエスト回数・行動不能を表示する'),
    _plain('農地記録を表示', '?show farm', '農地ごとの納屋・設置アイテム・敷地・栽培スペース・養牧スペースを表示する'),
    _typed(
      '農地記録を設定',
      '?set farm',
      'Discord で付けていた農地の記録を写す（納屋は借地契約にあるものだけ。書いていない農地は変わらない）',
      '?set farm\n●[農地の名前]\n【納屋】\n【設置アイテム】\n【敷地】\n【栽培スペース】\n【養牧スペース】',
    ),
    _typed(
      '顔アイコンを設定',
      '?set icon',
      '発言に付ける顔アイコンを決める（URL を書かなければ消す）',
      '?set icon [画像のURL]',
    ),
    _typed(
      '基本情報を設定',
      '?set sta',
      'ステータスの基本情報を設定する',
      '?set sta [種族] [性別] [ライフパス1] [ライフパス2] [バースプレイス]',
    ),
    for (final (label, code) in _abilities)
      _typed(
        '$labelを設定',
        '?set $code',
        '能力値の$labelを設定する',
        '?set $code [基礎] [成長] [ライフパス] [クラス] [称号] [種族]',
      ),
    for (final (label, code) in _elements)
      _typed(
        '$labelを設定',
        '?set $code',
        '属性値の$labelを設定する',
        '?set $code [基礎] [称号] [種族]',
      ),
    _typed('レベルを更新', '?level', 'キャラクターのレベルを更新する', '?level [増減値]'),
    _typed('経験値を更新', '?exp', 'キャラクターの経験値を更新する', '?exp [増減値]'),
    _typed('決意を更新', '?det', 'キャラクターの決意を更新する', '?det [増減値]'),
    _typed('経験値と決意を更新', '?e&d', 'キャラクターの経験値と決意を更新する', '?e&d [増減値]'),
    _typed(
      'リソース倍率を設定',
      '?set resrate',
      'キャラクターのリソース倍率を設定する',
      '?set resrate [HP倍率] [SP倍率] [SAN倍率] [MP倍率] [HP加算] [SP加算] [SAN加算] [MP加算]',
    ),
    _typed('称号を追加', '?add sta 習得称号', '習得称号に追加する', '?add sta 習得称号 [称号名]'),
    _typed(
      'リストに追加',
      '?add sta',
      '習得称号／習得クラス／設定クラス／習得特性／習得スキルに追加する',
      '?add sta [リスト名] [称号/クラス/特性/スキル名]',
    ),
    _typed(
      'リストから削除',
      '?remove sta',
      '習得称号／習得クラス／設定クラス／習得特性／習得スキルから削除する',
      '?remove sta [リスト名] [称号/クラス/特性/スキル名]',
    ),
    _typed(
      'ディスティニースパイクを更新',
      '?sta ディスティニースパイク',
      'キャラクターのディスティニースパイクを更新する',
      '?sta ディスティニースパイク [ライフパス/特性/スキル/名] [増減個数]',
    ),
  ]),
  CommandCategory('所有品', [
    _plain('所有品を表示', '?show stg', 'キャラクターの所有品を表示する'),
    _paged('所有品を表示（ページ）', '?show stgp', '選んだページの所有品を表示する'),
    _typed(
      '所有品を更新',
      '?stg',
      'キャラクターの所有品を更新する（今のページ）',
      '?stg [リスト名] [アイテム名] [増減個数]',
    ),
    _typed(
      '所有品を更新（ページ）',
      '?stgp',
      'ページを決めて所有品を更新する',
      '?stgp [ページ番号] [リスト名] [アイテム名] [増減個数]',
    ),
    _typed('装備の耐久を更新', '?dur', '所有品の装備耐久を更新する', '?dur [アイテム名/部位名] [増減耐久]'),
    _typed(
      '装備の耐久を更新（ページ）',
      '?durp',
      'ページを決めて装備耐久を更新する',
      '?durp [ページ番号] [アイテム名] [増減耐久]',
    ),
    _typed(
      '装備の最大耐久を設定',
      '?set maxdur',
      '所有品の装備最大耐久を設定する',
      '?set maxdur [アイテム名] [最大耐久]',
    ),
    _typed(
      '装備の最大耐久を設定（ページ）',
      '?set maxdurp',
      'ページを決めて装備最大耐久を設定する',
      '?set maxdurp [ページ番号] [アイテム名] [最大耐久]',
    ),
    _typed('所持金を更新', '?coin', 'キャラクターの所持金を更新する', '?coin [増減値]'),
    _paged('所有品ページを切り替え', '?set stgpage', '所有品のページを切り替える'),
  ]),
  CommandCategory('装備', [
    _plain('装備を表示', '?show eqp', 'キャラクターの装備を表示する'),
    _typed(
      '装備を設定',
      '?set eqp',
      'キャラクターの装備を設定する（空は「-」）',
      '?set eqp [右手] [左手] [頭] [胴体] [脚/足] [アクセサリー1] [アクセサリー2]',
    ),
    _paged('装備ページを切り替え', '?set eqppage', '装備のページを切り替える'),
    _plain('リソースを表示', '?show res', 'キャラクターのリソースを表示する'),
    _typed(
      'リソースを設定',
      '?set res',
      'キャラクターのリソースを設定する',
      '?set res [HP] [SP] [SAN] [MP]',
    ),
    _typed(
      '装備のリソース倍率を設定',
      '?set eqprate',
      'キャラクターの装備のリソース倍率を設定する',
      '?set eqprate [倍率]',
    ),
    _typed('HPを更新', '?hp', 'キャラクターのHPを更新する', '?hp [増減値]'),
    _typed('SPを更新', '?sp', 'キャラクターのSPを更新する', '?sp [増減値]'),
    _typed('SANを更新', '?san', 'キャラクターのSANを更新する', '?san [増減値]'),
    _typed('MPを更新', '?mp', 'キャラクターのMPを更新する', '?mp [増減値]'),
    _plain('能力値ボーナスを表示', '?show res bon', 'キャラクターの能力値ボーナスを表示する'),
    _plain('属性値ボーナスを表示', '?show ele bon', 'キャラクターの属性値ボーナスを表示する'),
    _typed(
      '能力値ボーナスを設定',
      '?set res bon',
      'キャラクターの能力値ボーナスを設定する',
      '?set res bon [生命B] [精神B] [筋力B] [知力B] [魔力B] [器用B] [敏捷B] [感知B] [魅力B] [幸運B]',
    ),
    _typed(
      '属性値ボーナスを設定',
      '?set ele bon',
      'キャラクターの属性値ボーナスを設定する',
      '?set ele bon [火属性B] [水属性B] [風属性B] [電属性B] [冷属性B] [土属性B] [光属性B] [闇属性B]',
    ),
    for (final (label, code) in [..._abilities, ..._elements])
      _typed(
        '$labelのボーナス変動値',
        '?set ${code}rate',
        '$labelのボーナス変動値を設定する',
        '?set ${code}rate [倍率] [加算]',
      ),
    _typed(
      '装備スキルを追加',
      '?add eqp 装備スキル',
      'キャラクターの装備スキルを追加する',
      '?add eqp 装備スキル [スキル名]',
    ),
    _typed(
      '装備スキルを削除',
      '?remove eqp 装備スキル',
      'キャラクターの装備スキルを削除する',
      '?remove eqp 装備スキル [スキル名]',
    ),
    _typed('バフを更新', '?buff', 'キャラクターのバフを更新する', '?buff [バフ名] [増減個数]'),
    _plain('バフをリセット', '?reset buff', 'キャラクターのバフをリセットする'),
    _typed('現在位置を設定', '?set area', '現在位置を設定する', '?set area [エリア名]'),
    _typed('所持品を更新', '?inv', 'キャラクターの所持品を更新する', '?inv [アイテム名] [増減個数]'),
    _typed('武器威力を登録', '?set wep', '武器威力1を登録する', '?set wep [武器威力ダイス]'),
    _typed('武器威力を登録（2）', '?set wep2', '武器威力2を登録する', '?set wep2 [武器威力ダイス]'),
    _typed('武器威力を登録（3）', '?set wep3', '武器威力3を登録する', '?set wep3 [武器威力ダイス]'),
    _typed('メモを設定', '?set memo', 'メモを設定する', '?set memo [自由設定]'),
  ]),
  CommandCategory('別のキャラクター', [
    _plain('別のキャラクターのリソースを表示', '?show master res', 'ほかのキャラクターのリソースを表示する'),
    _typed(
      '別のキャラクターのHPを更新',
      '?master hp',
      'ほかのキャラクターのHPを更新する',
      '?master hp [キャラクター名] [数値]',
    ),
    _typed(
      '別のキャラクターのSPを更新',
      '?master sp',
      'ほかのキャラクターのSPを更新する',
      '?master sp [キャラクター名] [数値]',
    ),
    _typed(
      '別のキャラクターのSANを更新',
      '?master san',
      'ほかのキャラクターのSANを更新する',
      '?master san [キャラクター名] [数値]',
    ),
    _typed(
      '別のキャラクターのMPを更新',
      '?master mp',
      'ほかのキャラクターのMPを更新する',
      '?master mp [キャラクター名] [数値]',
    ),
  ]),
  CommandCategory('探索・戦闘', [
    _typed('探索を始める', '?enc', 'エリアの進行表を振って遭遇する'),
    _plain('参加', '?add party', 'パーティーを結成・参加する（戦闘にも参加する）'),
    _plain('離脱', '?leave party', 'パーティーから離脱する'),
    _plain('戦闘開始', '?battle start', '参加者がそろったら戦闘を始める'),
    _plain('行動宣言', '?dec', '使えるスキルを一覧で出す'),
    _plain('行動終了', '?end', 'このキャラクターの行動を終える'),
    _plain('ドロップ', '?drop', '戦闘で得た品を見る'),
    _plain('戦闘の状態', '?battle status', '今の状況を確かめる'),
  ]),
  CommandCategory('バトル（ダイス・NPC）', [
    _typed('ダイスを振る', '?r', 'ダイスを振る（下の「ダイスの書き方」も使える）', '?r [ダイス]'),
    _typed('連続でダイスを振る', '?rr', '同じダイスを続けて振る', '?rr [回数] [ダイス]'),
    _typed('ランダムに選ぶ', '?p', '要素を重複しないようにランダムで選ぶ', '?p [個数] [要素名1] [...]'),
    _typed(
      '連続でランダムに選ぶ',
      '?pp',
      '連続で要素を重複しないようにランダムで選ぶ',
      '?pp [回数] [個数] [要素名1] [...]',
    ),
    _plain('耐久ロール', '?durr', '耐久ロールを振る'),
    _plain('重症ロール', '?sevr', '重症ロールを振る'),
    _plain('狂気ロール', '?madr', '狂気ロールを振る'),
    _plain('全滅ロール', '?dthr', '全滅ロールを振る'),
    _typed(
      'NPCのリソースを表示',
      '?show npc res',
      'NPCのリソースを表示する',
      '?show npc res [キャラクター名]',
    ),
    _typed(
      'NPCのリソースを設定',
      '?set npc res',
      'NPCのリソースを設定する',
      '?set npc res [キャラクター名] [HP]',
    ),
    _typed('NPCのHPを更新', '?npc hp', 'NPCのHPを更新する', '?npc hp [キャラクター名] [数値]'),
    _typed(
      'NPCの能力値ボーナスを表示',
      '?show npc res bon',
      'NPCの能力値ボーナスを表示する',
      '?show npc res bon [キャラクター名]',
    ),
    _typed(
      'NPCの属性値ボーナスを表示',
      '?show npc ele bon',
      'NPCの属性値ボーナスを表示する',
      '?show npc ele bon [キャラクター名]',
    ),
    _typed(
      'NPCの能力値ボーナスを設定',
      '?set npc res bon',
      'NPCの能力値ボーナスを設定する',
      '?set npc res bon [キャラクター名] [能力値B]',
    ),
    _typed(
      'NPCの属性値ボーナスを設定',
      '?set npc ele bon',
      'NPCの属性値ボーナスを設定する',
      '?set npc ele bon [キャラクター名] [属性値B]',
    ),
    _typed('NPCのダイスを振る', '?npc r', 'NPCのダイスを振る', '?npc r [ダイス]'),
  ]),
  CommandCategory('ダイスの書き方（入力欄に書き足す）', [
    _syntax('武器威力1のロール', '武器R:', '武器R:[スキル値]（wepR:[スキル値] でもよい）'),
    _syntax('武器威力2のロール', '武器2R:', '武器2R:[スキル値]（wep2R:[スキル値] でもよい）'),
    _syntax('武器威力3のロール', '武器3R:', '武器3R:[スキル値]（wep3R:[スキル値] でもよい）'),
    for (final (label, code) in _abilities)
      _syntax(
        '$labelボーナス',
        '[$label'
            'B]',
        '$labelボーナスを参照する（[${code}B] でもよい）',
      ),
    for (final (label, code) in _elements)
      _syntax(
        '$labelボーナス',
        '[$label'
            'B]',
        '$labelボーナスを参照する（[${_elementAlias(code)}B] でもよい）',
      ),
    for (final (label, code) in _abilities)
      _syntax(
        '$labelロール',
        '${label}R',
        '1d100*[$label'
            'B] のロール（${code}R でもよい）',
      ),
    for (final (label, code) in _elements)
      _syntax(
        '$labelロール',
        '${label}R',
        '1d100*[$label'
            'B] のロール（${_elementAlias(code)}R でもよい）',
      ),
  ]),
];
