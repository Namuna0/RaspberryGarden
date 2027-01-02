import 'dart:math' as math;

import '../utils/discord_text.dart';
import 'pending_gain.dart';

/// 料金の通貨の名前（正規表現）。決まった通貨のほか、カタカナ・漢字の名前なら何でも通貨として読む（Bot の UnitPattern と同じ）。
const feeUnitPattern =
    '(?:ジルダ|フィファナ|莱銭|穂銭|'
    '(?!レベル|ターン|ポイント|ダメージ|スタック|時間|分間|日間|週間|年間|回目|個分|人分)'
    '[ァ-ヶー一-龥々]{2,})';

/// 戦況（/api/battle/status）。戦闘が無いときは inCombat が false。
class BattleStatus {
  const BattleStatus({
    required this.inCombat,
    this.busy = false,
    this.started = false,
    this.isHost = false,
    this.joined = false,
    this.areaLog = false,
    this.resultPhase = false,
    this.continues = false,
    this.canSurrender = false,
    this.test = false,
    this.gains = const [],
    this.result,
    this.turn = 0,
    this.finished = false,
    this.lastRun = '',
    this.run,
    this.records = const [],
    this.area = '',
    this.progress = '',
    this.rolls = const [],
    this.activeTeam = '',
    this.phaseName = '',
    this.phase = '',
    this.enemies = const [],
    this.party = const [],
    this.prompt,
    this.actionable = const [],
    this.actors = const [],
    this.turnHolder = '',
    this.counterRoot = '',
    this.counterRoll,
    this.events = const [],
    this.lastEventSeq,
  });

  factory BattleStatus.fromJson(Map<String, dynamic> json) {
    final promptJson = json['prompt'];
    final resultJson = json['result'];
    return BattleStatus(
      inCombat: json['inCombat'] == true,
      busy: json['busy'] == true,
      started: json['started'] == true,
      isHost: json['isHost'] == true,
      joined: json['joined'] == true,
      areaLog: json['areaLog'] == true,
      resultPhase: json['resultPhase'] == true,
      continues: json['continues'] == true,
      canSurrender: json['canSurrender'] == true,
      test: json['test'] == true,
      gains: PendingGain.listFrom(json['gains']),
      result: resultJson is Map<String, dynamic>
          ? BattleResult.fromJson(resultJson)
          : null,
      turn: (json['turn'] as num?)?.toInt() ?? 0,
      finished: json['finished'] == true,
      lastRun: appText(json['lastRun']?.toString() ?? ''),
      run: BattleRun.fromJson(json['run']),
      records: [for (final r in _strings(json['records'])) appText(r)],
      area: json['area']?.toString() ?? '',
      progress: json['progress']?.toString() ?? '',
      rolls: [
        for (final r in json['rolls'] as List<dynamic>? ?? const [])
          BattleProgressRoll.fromJson(r as Map<String, dynamic>),
      ],
      activeTeam: json['activeTeam']?.toString() ?? '',
      phaseName: json['phaseName']?.toString() ?? '',
      phase: json['phase']?.toString() ?? '',
      enemies: _strings(json['enemies']),
      party: _strings(json['party']),
      prompt: promptJson is Map<String, dynamic>
          ? BattlePrompt.fromJson(promptJson)
          : null,
      actionable: _strings(json['actionable']),
      actors: (json['actors'] as List<dynamic>? ?? [])
          .map((e) => BattleActor.fromJson(e as Map<String, dynamic>))
          .toList(),
      turnHolder: json['turnHolder']?.toString() ?? '',
      counterRoot: json['counterRoot']?.toString() ?? '',
      counterRoll: switch (json['counterRoll']) {
        {'roll': final num roll, 'target': final num target} => (
          roll: roll.toDouble(),
          target: target.toDouble(),
          ok: json['counterRoll']['ok'] as bool?,
        ),
        _ => null,
      },
      events: (json['events'] as List<dynamic>? ?? [])
          .map((e) => BattleEvent.fromJson(e as Map<String, dynamic>))
          .toList(),
      lastEventSeq: (json['lastEventSeq'] as num?)?.toInt(),
    );
  }

  static const none = BattleStatus(inCombat: false);

  final bool inCombat;
  final bool busy;

  /// 戦闘の受付が終わって、戦闘が始まっているか。
  final bool started;

  /// 今の戦闘の進行役か（戦闘開始などを押せるのは進行役だけ）。
  final bool isHost;

  /// 戦闘の開始前：自分がもうパーティーに参加しているか。
  final bool joined;

  /// この戦闘の記録が、現在地のエリアのチャンネルにあるか（false ならチャットの部屋）。
  final bool areaLog;
  final bool resultPhase;

  /// 結果のあと、進行ロールの残りに進めるか（勝てば続けて次の進行・戦闘を行う）。
  final bool continues;

  /// 降参を宣言できるか（パーティーの代表者で、戦闘の決着がまだついていない）。
  final bool canSurrender;

  /// 試しの戦闘か（閉じると、HP や状態などが戦闘前の値に戻る）。
  final bool test;

  /// 自分の記録待ちの入手（記録先のリストを、窓で選んでもらう）。
  final List<PendingGain> gains;

  /// 戦闘の結果（結果の段階のときだけ入る）。見出しと、この探索で得た品。
  final BattleResult? result;
  final int turn;

  /// 探索が遭遇なしで完了し、まだ閉じていないか（戦闘の画面は出さず、結果だけを伝える）。
  final bool finished;

  /// 前回の探索の結果（例：アルゼーペン近郊　進行：5/5（完了））。finished のときだけ入る。
  final String lastRun;

  /// そのとき進んだ進行ロール（1回ずつ見せる）。古い Bot と、続けられなかったときは null。
  final BattleRun? run;

  /// 参加者を集めているあいだ：ここまでの進行ロールで、データベースに記録した内容。
  final List<String> records;

  /// 探索のエリア名（遭遇が決まった後）。
  final String area;

  /// 探索の進み具合（例：進行：2/5）。
  final String progress;

  /// 進行ロールの一覧（遭遇しても止めずに、初めに全部振った結果）。進行ロールの戦闘でなければ空。
  final List<BattleProgressRoll> rolls;
  final String activeTeam;

  /// フェーズの名前（例：メインフェーズ）と、その記号（Encounter・Action など）。
  final String phaseName;
  final String phase;

  /// 今がエンカウントフェーズか（ターンはまだ始まっていない。チームの番は出さない）。
  bool get inEncounter => phase == 'Encounter';

  /// 直近のフェーズの移行・行動順が回ってきた知らせ（上の帯に、次の知らせが来るまで出す）。無ければ null。
  BattleEvent? get latestNotice {
    for (final e in events.reversed) {
      if (e.isPhaseNotice) return e;
    }
    return null;
  }

  /// 参加者を集めているところか（エリアとエネミーは決まっていて、まだ始まっていない）。
  bool get gathering => inCombat && !started && area.isNotEmpty;

  /// 参加者を集めているあいだに「参加」を押せるか（もう参加していれば押せない）。
  bool get canJoin =>
      gathering &&
      !joined &&
      !actors.any((a) => a.mine) &&
      (prompt?.buttons.any((b) => b.command == '?add party') ?? true);

  /// 戦場に並べるキャラクター。参加者を集めているあいだに、古い Bot がキャラクターを
  /// 送ってこなければ、名前だけで並べる。
  List<BattleActor> get standing => !gathering || actors.isNotEmpty
      ? actors
      : [
          for (final (team, names) in [('敵', enemies), ('味方', party)])
            for (final name in names)
              BattleActor(
                id: name,
                name: name,
                team: team,
                isNpc: team == '敵',
                mine: false,
                state: '',
                act: 0,
                resources: const [],
                buffs: const [],
              ),
        ];

  /// この戦闘のリザルトの知らせのうち、獲得した品ではないもの（ボス討伐など）。
  List<String> get resultNotes {
    final from = events.lastIndexWhere(
      (e) => e.kind == 'phase' && e.tags.firstOrNull == 'Result',
    );
    if (from < 0) return const [];
    return [
      for (final e in events.skip(from))
        if (e.kind == 'drop' && !e.text.contains('《')) e.text,
    ];
  }

  /// 受付中のエネミー名と、参加しているキャラクター名。
  final List<String> enemies;
  final List<String> party;

  /// 直前の案内（選べる名前と、押すと送るボタン）。無ければ null。
  final BattlePrompt? prompt;

  /// 今行動できるキャラクターの名前。
  final List<String> actionable;
  final List<BattleActor> actors;

  /// 今の番の人（行動する人）の id。決まっていなければ空。
  final String turnHolder;

  /// カウンターを選んでいる間の、起点の行動をした人の ID（その人の達成値を残して見せる）。無ければ空。
  final String counterRoot;

  /// そのときの、起点の行動の達成値と目標値（カウンターが参照する今の値）。古い Bot では null。
  final ({double roll, double target, bool? ok})? counterRoll;

  /// 戦場の出来事（新しいものが後ろ）。画面の上の知らせと、キャラクターの上の印にする。
  final List<BattleEvent> events;

  /// Bot がこの応答を作った時点の出来事の番号。無い応答（読み直し中など）は null。
  final int? lastEventSeq;
}

List<String> _strings(Object? value) =>
    (value as List<dynamic>? ?? []).map((e) => e.toString()).toList();

String? _nonEmpty(Object? value) {
  final text = value?.toString() ?? '';
  return text.isEmpty ? null : text;
}

/// 進行ロール1回分の結果（戦闘の画面の一覧に出す）。
class BattleProgressRoll {
  const BattleProgressRoll({
    required this.step,
    required this.die,
    required this.text,
    this.now = false,
    this.done = false,
    this.encounter = false,
    this.notes = const [],
  });

  factory BattleProgressRoll.fromJson(Map<String, dynamic> json) =>
      BattleProgressRoll(
        step: (json['step'] as num?)?.toInt() ?? 0,
        die: (json['die'] as num?)?.toInt() ?? 0,
        text: json['text']?.toString() ?? '',
        now: json['now'] == true,
        done: json['done'] == true,
        encounter: json['encounter'] == true,
        notes: [for (final n in _strings(json['notes'])) appText(n)],
      );

  /// 何も起こらない出目か。
  bool get empty => text == '何もなし';

  /// 何回目の進行ロールか、出目、何が起こるか（遭遇するエネミー・イベントの名前）。
  final int step;
  final int die;
  final String text;

  /// 今の戦闘のものか、もう済んだものか。
  final bool now;
  final bool done;

  /// エネミーと遭遇したか。
  final bool encounter;

  /// その回に起きたこと（イベントの結果・環境効果の判定など）。
  final List<String> notes;
}

/// 進行ロールで進んだところ（遭遇せずに終わったとき、戦闘の画面で1回ずつ見せてから、結果を出す）。
class BattleRun {
  const BattleRun({
    required this.area,
    required this.rolls,
    this.from = 0,
    this.to = 0,
    this.closing = '',
    this.records = const [],
  });

  static BattleRun? fromJson(Object? json) => json is! Map<String, dynamic>
      ? null
      : BattleRun(
          area: json['area']?.toString() ?? '',
          from: (json['from'] as num?)?.toInt() ?? 0,
          to: (json['to'] as num?)?.toInt() ?? 0,
          closing: json['closing']?.toString() ?? '',
          records: [for (final r in _strings(json['records'])) appText(r)],
          rolls: [
            for (final r in json['rolls'] as List<dynamic>? ?? const [])
              BattleProgressRoll.fromJson(r as Map<String, dynamic>),
          ],
        );

  final String area;

  /// 振った全ての結果。このうち [from] 回目の次から [to] 回目までが、今回進んだところ。
  final List<BattleProgressRoll> rolls;
  final int from;
  final int to;

  /// 全ての進行ロールを終えたときの知らせ（「進行ロール達成」など）。まだ残っていれば空。
  final String closing;

  /// データベースに記録した内容。
  final List<String> records;

  /// 今回進んだところ。
  List<BattleProgressRoll> get steps => [
    for (final r in rolls)
      if (r.step > from && r.step <= to) r,
  ];

  /// 今回進んだところで、一度も遭遇しなかったか。
  bool get peaceful => !steps.any((r) => r.encounter);
}

/// 戦場の出来事。kind は encounter（遭遇）・progress（進行ロール）・skill（スキルの発動と成否）・approach（接近）・drop（ドロップ）・
/// hit（攻撃を受けた。actorId は受けた人、text は「物理」か「魔法」）・
/// act（ターンの開始時に効果で ACT が変わった。text は理由と変化）・phase（フェーズの移行）・turn（行動順が回ってきた）。phase と turn は上の帯に出す。
/// injury（重症ロールの結果。skill は付いた重症で、付かなければ空。text は効果、roll は出目）は、閉じるまで消えない窓で出す。
class BattleEvent {
  const BattleEvent({
    required this.seq,
    required this.kind,
    required this.actorId,
    required this.actor,
    required this.skill,
    required this.ok,
    required this.text,
    this.roll,
    this.target,
    this.amount,
    this.reaction,
    this.tags = const [],
  });

  factory BattleEvent.fromJson(Map<String, dynamic> json) => BattleEvent(
    seq: (json['seq'] as num?)?.toInt() ?? 0,
    kind: json['kind']?.toString() ?? '',
    actorId: json['actorId']?.toString() ?? '',
    actor: json['actor']?.toString() ?? '',
    skill: json['skill']?.toString() ?? '',
    ok: json['ok'] is bool ? json['ok'] as bool : null,
    text: appText(json['text']?.toString() ?? ''),
    roll: (json['roll'] as num?)?.toDouble(),
    target: (json['target'] as num?)?.toDouble(),
    amount: (json['amount'] as num?)?.toDouble(),
    reaction: json['reaction']?.toString(),
    tags: [
      if (json['tags'] case final List<dynamic> list)
        for (final t in list) t.toString(),
    ],
  );

  /// スキルのカテゴリー（〈攻撃〉〈魔法〉〈火精〉など）。演出の形と色を決める。古い Bot では空。
  final List<String> tags;

  /// 失敗しなかった〈回避〉〈防御〉のスキルで「回避」か「防御」（それ以外は null）。
  final String? reaction;

  /// 発動ロールの達成値と目標値（スキル。ロールが無ければ null）。
  final double? roll;
  final double? target;

  /// 攻撃で受けたダメージ（攻撃を受けた出来事）。
  final double? amount;

  final int seq;
  final String kind;
  final String actorId;
  final String actor;
  final String skill;

  /// 判定の成否（判定の無いスキル・遭遇などは null）。
  final bool? ok;
  final String text;

  /// 行動の消費（kind が cost のとき。リソース → 量。tags の「SP:5」を読む）。
  Map<String, double> get costs => {
    if (kind == 'cost')
      for (final tag in tags)
        if (tag.split(':') case [final name, final value])
          if (double.tryParse(value) case final amount?) name: amount,
  };

  /// ターンの開始時の効果で増えた ACT（タグ「ACT:6」。古い Bot では 0）。
  double get actGain {
    if (kind != 'act') return 0;
    for (final tag in tags) {
      if (tag.startsWith('ACT:')) return double.tryParse(tag.substring(4)) ?? 0;
    }
    return 0;
  }

  /// フェーズの移行・行動順が回ってきた知らせか（戦場の知らせではなく、上の帯に出す）。
  bool get isPhaseNotice => kind == 'phase' || kind == 'turn';

  /// 重症ロールの結果か（戦場の知らせではなく、窓で出す）。
  bool get isInjury => kind == 'injury';
}

/// 直前の案内。Bot が次に求めている入力を、名前と日本語のボタンで持つ。
class BattlePrompt {
  const BattlePrompt({
    required this.text,
    this.choices = const [],
    this.maxSelections = 1,
    this.buttons = const [],
    this.kind = 'choice',
    this.typed = false,
    this.input = '',
    this.forMe = true,
    this.detail = '',
    this.area = false,
    this.countLabel = '',
    this.countUnit = '回',
    this.countNote = '',
    this.count = 1,
    this.maxCount = 1,
    this.title = '',
    this.unavailable = const [],
  });

  factory BattlePrompt.fromJson(Map<String, dynamic> json) {
    final max = (json['maxSelections'] as num?)?.toInt() ?? 1;
    return BattlePrompt(
      text: cleanText(json['text']?.toString() ?? ''),
      choices: (json['choices'] as List<dynamic>? ?? [])
          .map((e) => BattleChoice.fromJson(e as Map<String, dynamic>))
          .toList(),
      maxSelections: max < 1 ? 1 : max,
      buttons: (json['buttons'] as List<dynamic>? ?? [])
          .map((e) => BattlePromptButton.fromJson(e as Map<String, dynamic>))
          // 「ドロップを再表示」（?drop）は出さない。戦利品は結果の画面に出すので、アプリでは要らない。
          .where((b) => b.command != '?drop')
          .toList(),
      kind: json['kind']?.toString() ?? 'choice',
      typed: json['typed'] == true,
      input: json['input']?.toString() ?? '',
      forMe: json['forMe'] == true,
      detail: json['detail']?.toString() ?? '',
      unavailable: UnavailableSkill.listFrom(json['unavailable']),
    );
  }

  static final _commandParen = RegExp(r'[（(][^）)]*\?[^）)]*[）)]');
  static final _command = RegExp(r'\?[A-Za-z]');

  /// 画面に出す文章にする。Discord 向けの宛先（<@123>）や「>>」と、操作の書き方（?battle start など）は外す。
  /// 操作はボタンと入力欄で示すため、書き方だけの行は出さない。
  static String cleanText(String text) {
    final lines = <String>[];
    for (final raw in appText(text).split('\n')) {
      final line = raw.replaceAll(_commandParen, '').trimRight();
      if (_command.hasMatch(line)) continue;
      lines.add(line);
    }
    return lines.join('\n').trim();
  }

  final String text;

  /// 名前で選ぶ選択肢。value は ?s に渡す番号。
  final List<BattleChoice> choices;

  /// スキルの一覧に出せないスキル（自動の戦闘で処理できない）と、その理由。
  final List<UnavailableSkill> unavailable;

  /// いくつまで選べるか（2以上なら複数選択）。
  final int maxSelections;

  /// 押すとそのコマンドを送るボタン。
  final List<BattlePromptButton> buttons;

  /// 案内の種類。declare はスキルを選んだあとの窓（スキルの詳細を上に出し、対象・消費・武器・属性・使用方法を同じ窓で選ぶ）、
  /// execute は宣言後の実行処理、declaration は非戦闘の宣言の確認、choice はそれ以外の選択。
  final String kind;

  /// 番号を入力してもらう案内か（同じ対象を重ねて選ぶとき）。このときだけ入力欄を出す。
  final bool typed;

  /// ?s に入れてもらうものの種類。number（目標値・消費量）・text（名前）、無ければ空。このときも入力欄を出す。
  final String input;

  /// 入力欄を出すか（番号を入力してもらう案内か、数値・名前を入れてもらう案内）。
  bool get asksInput => typed || input.isNotEmpty;

  /// 入力欄の案内の文字。
  String get inputHint => switch (input) {
    'number' => '数値を入力',
    'text' => choices.isEmpty ? '名前を入力' : '名前で指定するときは、ここに入力',
    _ => '番号を入力（複数は空白で区切る）',
  };

  /// 宛先に自分が入っているか。自分宛ての案内だけ、自動で窓を開く（他の人の処理では開かない）。
  /// 自分の操作の窓（Bot の案内が無いときの操作）は、自分の操作なので true。
  final bool forMe;

  /// スキルの詳細（データと同じ書き方の文章）。窓では、案内の文章より上にデータと同じ囲みで出す。
  final String detail;

  /// エリア・施設の行動の宣言か（スキルではないので、見出しを変える）。
  final bool area;

  /// 続けて宣言する回数（採取・製作）や、まとめて受注する数（クエスト）。[countUnit] は数の単位。[maxCount] が2以上なら、宣言の確認の窓の中で選べる（押すと「?count 回数」）。
  final String countLabel;
  final String countUnit;

  /// 選んだ数にできなかった理由（所持金が足りないなど）。
  final String countNote;
  final int count;
  final int maxCount;

  /// 窓の見出し。空なら、案内の種類で決まる見出し。
  final String title;

  bool get multi => maxSelections > 1;

  /// 宣言の確認の見出し。購入・交換・宿泊などの施設やエリアの行動はスキルではないので、スキルとは呼ばない。
  /// 手元の窓は、エリアの行動か（[area]）が分かっている。Bot の案内は文章だけなので、
  /// 1行目（「キャラクター名：行動の名前」）の名前の頭で見分ける。
  static final _facilityLabel = RegExp(
    r'・.+（(\d+'
    '$feeUnitPattern'
    r'|《[^《》]+》×\d+)）$',
  );

  static final _recipeLine = RegExp(r'^レシピ：(.+)$', multiLine: true);

  static String declarationHeading(String text, {bool area = false}) {
    final first = text.trimLeft().split('\n').first;
    final at = first.indexOf('：');
    final name = at < 0 ? first : first.substring(at + 1);
    if (name.startsWith('購入・')) return '購入します';
    if (name.startsWith('販売・')) return '販売します';
    if (name.startsWith('交換・')) return '交換します';
    if (area) return '行動を宣言します';
    // レシピは、スキルの名前（《鍛冶》など）だけでは何を作るか分からないので、作るものを見出しに出す
    final recipe = _recipeLine.firstMatch(text)?.group(1);
    if (recipe != null) return 'レシピを宣言します：$recipe';
    const actions = [
      '宿泊',
      '修理',
      '治療',
      '食事',
      '採取',
      '特殊行動',
      '進行',
      'ボス戦',
      '移動',
      '捕獲',
      'クエスト納品',
      'クエスト達成',
      'クエスト報酬',
      'クエスト放棄',
    ];
    if (actions.any((a) => name.startsWith('$a・') || name.startsWith('$a（'))) {
      return '行動を宣言します';
    }
    // 施設ごとに名前の違う行動（「ヒーリング・癒術師の家（12フィファナ）」）は、施設と料金が付いていることで見分ける
    if (_facilityLabel.hasMatch(name)) return '行動を宣言します';
    return 'スキルを宣言します';
  }

  /// 窓の見出し（案内の種類ごと）。
  String get heading => switch (kind) {
    _ when title.isNotEmpty => title,
    'declare' => 'スキルを宣言',
    'target' => '対象選択',
    'other' => 'その他の処理',
    'execute' => '実行処理',
    'declaration' => declarationHeading(text, area: area),
    'blocked' => '今は宣言できません',
    'result' => '処理結果',
    'wipe' => '全滅ロール',
    'gain' => '入手の記録',
    _ => '今やること',
  };

  /// 同じ案内かを見分ける鍵。同じ案内が続くあいだは、窓を開き直さない。
  /// 窓の中で数を選ぶ案内は、数を変えると文章（予定の数）も変わるが、同じ案内とする。
  String get key => [
    kind,
    typed,
    input,
    if (maxCount > 1) countLabel else ...[text, detail],
    for (final b in buttons) b.command,
    for (final c in choices) c.value,
  ].join('|');
}

/// 戦闘の結果。見出し（「エネミーを全て撃破しました。」など）と、この探索で得た品、入手を記録した内容。
class BattleResult {
  const BattleResult({
    required this.headline,
    this.loot = const [],
    this.records = const [],
    this.wiped = false,
  });

  factory BattleResult.fromJson(Map<String, dynamic> json) => BattleResult(
    headline: json['headline']?.toString() ?? '',
    loot: (json['loot'] as List<dynamic>? ?? [])
        .map((e) => BattleLoot.fromJson(e as Map<String, dynamic>))
        .toList(),
    records: [
      for (final r in json['records'] as List<dynamic>? ?? [])
        appText(r.toString()),
    ],
    wiped: json['wiped'] == true,
  );

  final String headline;

  /// 味方が全滅した（全滅ロールを行う）。
  final bool wiped;
  final List<BattleLoot> loot;

  /// この戦闘で入手を記録したときの表示（実行した ?stg・?coin と、その結果）。
  final List<String> records;
}

/// 獲得した品（名前と個数）。
class BattleLoot {
  const BattleLoot({required this.name, required this.count});

  factory BattleLoot.fromJson(Map<String, dynamic> json) => BattleLoot(
    name: json['name']?.toString() ?? '',
    count: (json['count'] as num?)?.toInt() ?? 0,
  );

  final String name;
  final int count;
}

/// 名前で選ぶ選択肢。
class BattleChoice {
  const BattleChoice({required this.value, required this.label});

  factory BattleChoice.fromJson(Map<String, dynamic> json) => BattleChoice(
    value: json['value']?.toString() ?? '',
    label: json['label']?.toString() ?? '',
  );

  /// ?s に渡す番号。
  final String value;

  /// 画面に出す名前（スキル名・対象の名前など）。
  final String label;
}

/// 自動の戦闘で処理できないため、宣言できないスキル。
class UnavailableSkill {
  const UnavailableSkill({required this.label, required this.reason});

  /// Bot の返事（前の Bot には無い）から読む。
  static List<UnavailableSkill> listFrom(Object? json) => [
    for (final e in json as List<dynamic>? ?? [])
      if (e is Map<String, dynamic>)
        UnavailableSkill(
          label: e['label']?.toString() ?? '',
          reason: e['reason']?.toString() ?? '',
        ),
  ];

  final String label;
  final String reason;
}

/// 押すと command を送るボタン。style は primary / success / secondary / danger。
class BattlePromptButton {
  const BattlePromptButton({
    required this.label,
    required this.command,
    this.style = 'secondary',
  });

  factory BattlePromptButton.fromJson(Map<String, dynamic> json) =>
      BattlePromptButton(
        label: json['label']?.toString() ?? '',
        command: json['command']?.toString() ?? '',
        style: json['style']?.toString().toLowerCase() ?? 'secondary',
      );

  final String label;
  final String command;
  final String style;
}

class BattleResource {
  const BattleResource({
    required this.name,
    required this.value,
    required this.max,
  });

  factory BattleResource.fromJson(Map<String, dynamic> json) => BattleResource(
    name: json['name']?.toString() ?? '',
    value: (json['value'] as num?)?.toDouble() ?? 0,
    max: (json['max'] as num?)?.toDouble() ?? 0,
  );

  final String name;
  final double value;
  final double max;

  /// 資源の並びの決まり（HP・SAN・SP・MP・ACT）。ここに無い名前は、後ろにもとの順で出す。
  static const order = ['HP', 'SAN', 'SP', 'MP', 'ACT'];

  /// 決まった並びに直す（Bot の返す順には頼らない）。同じ順位の資源は、もとの順を保つ。
  static List<BattleResource> ordered(List<BattleResource> resources) {
    int rankOf(int index) {
      final at = order.indexOf(resources[index].name);
      return at < 0 ? order.length : at;
    }

    final indexes = [for (var i = 0; i < resources.length; i++) i];
    indexes.sort((a, b) {
      final byRank = rankOf(a).compareTo(rankOf(b));
      return byRank != 0 ? byRank : a.compareTo(b);
    });
    return [for (final i in indexes) resources[i]];
  }
}

class BattleActor {
  const BattleActor({
    required this.id,
    required this.name,
    required this.team,
    required this.isNpc,
    required this.mine,
    required this.state,
    required this.act,
    this.actNote = '',
    required this.resources,
    required this.buffs,
    this.iconUrl,
    this.defense,
    this.approached = false,
  });

  factory BattleActor.fromJson(Map<String, dynamic> json) => BattleActor(
    iconUrl: _nonEmpty(json['iconUrl']),
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    team: json['team']?.toString() ?? '',
    isNpc: json['isNpc'] == true,
    mine: json['mine'] == true,
    state: json['state']?.toString() ?? '',
    act: (json['act'] as num?)?.toDouble() ?? 0,
    actNote: json['actNote']?.toString() ?? '',
    resources: (json['resources'] as List<dynamic>? ?? [])
        .map((e) => BattleResource.fromJson(e as Map<String, dynamic>))
        .toList(),
    buffs: (json['buffs'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList(),
    defense: (json['defense'] as num?)?.toDouble(),
    approached: json['approached'] == true,
  );

  final String id;
  final String name;
  final String team;
  final bool isNpc;
  final bool mine;
  final String state;
  final double act;

  /// ターンの開始時に効果で変わった ACT の内訳（「《猪突猛進》+6」。無ければ空）。
  final String actNote;
  final List<BattleResource> resources;
  final List<String> buffs;

  /// 防御点（Bot が答えないときは null）。
  final double? defense;

  /// 《接近》状態か。戦場では、アイコンを一歩前へ出す。
  final bool approached;

  /// Discord のアイコン（持ち主が Discord の利用者のとき）。無ければ null（頭文字の丸を出す）。
  final String? iconUrl;

  /// 味方か（味方以外はエネミー）。
  bool get isAlly => team == '味方';

  /// リソース（ACT も）を [changes] だけ増減したもの（消費やダメージを、演出に合わせて1つずつ見せる）。
  /// [approached] を渡せば、《接近》の見え方も変える。
  /// [state] も同じ（行動前など）。
  BattleActor adjusted(
    Map<String, double> changes, {
    bool? approached,
    String? state,
  }) => BattleActor(
    id: id,
    name: name,
    team: team,
    isNpc: isNpc,
    mine: mine,
    state: state ?? this.state,
    act: math.max(0, act + (changes['ACT'] ?? 0)),
    actNote: actNote,
    buffs: buffs,
    iconUrl: iconUrl,
    defense: defense,
    approached: approached ?? this.approached,
    resources: [
      for (final r in resources)
        if (changes[r.name] case final change?)
          BattleResource(
            name: r.name,
            value: math.max(
              0,
              r.max > 0 ? math.min(r.max, r.value + change) : r.value + change,
            ),
            max: r.max,
          )
        else
          r,
    ],
  );

  /// 名前で資源を探す（無ければ null）。
  BattleResource? resource(String name) {
    for (final r in resources) {
      if (r.name == name) return r;
    }
    return null;
  }

  /// HP の現在値（資源が無ければ null）。
  double? get hp => resource('HP')?.value;
}
