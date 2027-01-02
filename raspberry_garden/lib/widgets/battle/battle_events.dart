import '../../models/battle_status.dart';
import 'battle_cue.dart';
import 'battle_cut_in.dart';

/// 出来事の見え方（成功は緑、失敗は赤、遭遇とドロップは金、それ以外は白）。
enum BattleTone { neutral, success, failure, alert }

/// 攻撃を受けたときの衝撃の種類（〈物理〉は赤、〈魔法〉は青）。
enum BattleImpact { physical, magic }

/// 画面に一時的に出す出来事。actorId があれば、そのキャラクターの上に出す。無ければ戦場の上の知らせ。
/// impact があるものは、文字ではなく、アイコンの上の衝撃の演出として出す。
class BattleCallout {
  const BattleCallout({
    required this.id,
    required this.text,
    required this.tone,
    this.actorId = '',
    this.impact,
    this.step = 0,
    this.roll,
    this.rollTarget,
    this.amount,
    this.cue,
    this.cutIn,
    this.costs = const {},
    this.dice,
    this.approach = false,
    this.actGain = 0,
  });

  /// ターンの開始時の効果で増えた ACT（文字は戦場の上の知らせに出すので、ここでは数字だけ）。
  final double actGain;

  /// 行動順ロールのダイス目と達成値。区切りのアニメ（行動順ロール）と一緒に、アイコンの上で転がす。
  final InitiativeDice? dice;

  /// 《接近》した知らせか。これを見せるときに、アイコンを前へ出す。
  final bool approach;

  /// 行動の消費（リソース → 量）。宣言した直後に、ゲージを減らして見せる。
  final Map<String, double> costs;

  /// 戦場いっぱいに出す区切りのアニメ（戦闘開始・フェーズ・行動順・ターン・だれかの行動・戦闘終了・リザルト）。無ければ null。
  final BattleCutIn? cutIn;

  /// キャラクターの演出（動き・光の形・色）。出来事の種類とスキルのカテゴリーから決まる。無ければ null。
  final BattleCue? cue;

  /// 行動の結果として受けた人に出るもの（攻撃を受けた・回復・状態・戦闘不能）。
  /// 発動ロールのある行動では、サイコロが止まってから出す。
  bool get isOutcome => impact != null || (cue?.outcome ?? false);

  final int id;
  final String text;
  final BattleTone tone;
  final String actorId;
  final BattleImpact? impact;

  /// 何番目の行動の出来事か（0 から）。同時に届いた行動は、この順に間を空けて再生する。
  final int step;

  /// 発動ロールの達成値と目標値（サイコロの演出）。
  final double? roll;
  final double? rollTarget;

  /// 攻撃で受けたダメージ（数字が決まる演出）。
  final double? amount;
}

/// 戦況の出来事のうち、まだ見ていないものだけを取り出す。
/// 最初に読んだときは、今までの出来事は出さない（途中から開いても、昔の出来事を再生しない）。
/// Bot が再起動して番号が戻ったときは、そこから数え直す。
class BattleEventTracker {
  int? _seenSeq;
  int _id = 0;

  /// 直前の [update] で届いた重症ロール（番号 → それより前に見せるものの数）。窓を、起きた順のところで出すため。
  final Map<int, int> injuryAfter = {};

  /// 最後に見たフェーズの知らせ。まとめて届いた行動が、どのターンのものかを出すため。
  BattleEvent? _phase;

  /// 見た位置を忘れる。次の読み直しは今の状態を覚えるだけで、出来事は出さない
  /// （画面が隠れていた間の出来事を、戻ったときにまとめて再生しないため）。
  void reset() => _seenSeq = null;

  /// [gathered] は、参加者を集めている戦場で、相手と進行ロールの一覧をもう見せたか
  /// （見せていれば、戦闘開始のアニメでは繰り返さない）。
  /// [progress] は、まだ見せていない進行ロール。遭遇したところ・次の戦闘が始まるところで、先に1回ずつ見せる。
  List<BattleCallout> update(
    BattleStatus status, {
    bool gathered = false,
    BattleCutIn? progress,
  }) {
    injuryAfter.clear();
    final latest = status.lastEventSeq;
    if (latest == null) return const [];

    final seen = _seenSeq;
    if (seen == null || latest < seen) {
      _seenSeq = latest;
      _phase = null;
      return [
        if (progress != null && status.gathering)
          BattleCallout(
            id: ++_id,
            text: progress.title,
            tone: BattleTone.neutral,
            cutIn: progress,
          ),
      ];
    }

    final out = <BattleCallout>[];
    // スキルの出来事ごとに、行動の番号を進める（1回の読み直しで届いた複数の行動を、順に再生するため）。
    // 発動ロール（roll）の後に届いた同じ人のスキルの解決は、同じ行動として扱う。
    var step = 0;
    String? starter;
    // この行動の消費を、もう見せた人
    var paid = '';
    // 開始アニメは、それだけで1つの行動として数える（前後の行動と重ねない）
    var afterCutIn = false;
    void cutIn(BattleCutIn value) {
      if (out.isNotEmpty) step++;
      out.add(
        BattleCallout(
          id: ++_id,
          text: value.title,
          tone: BattleTone.neutral,
          step: step,
          cutIn: value,
        ),
      );
      starter = null;
      afterCutIn = true;
    }

    final opens = status.events.any(
      (e) => e.seq > seen && e.kind == 'phase' && e.tags.firstOrNull == 'Encounter',
    );
    // 次の戦闘までの進行の知らせは、戦闘開始のアニメの中に出す
    final lines = <String>[];
    var opened = false;
    final walks = progress != null && (status.gathering || opens);
    if (walks) cutIn(progress);
    for (final e in status.events) {
      if (e.seq <= seen) continue;
      if (e.kind == 'phase' && e.tags.isNotEmpty) _phase = e;
      if (e.isInjury) injuryAfter[e.seq] = out.length;
      if (opens && !opened && e.kind == 'progress') {
        // 出目は進行ロールの一覧に出るので、判定やイベントなど、それ以外に起きたことだけを残す
        if (!walks && !_plainRoll.hasMatch(e.text)) lines.add(e.text);
        continue;
      }
      if (opens && e.kind == 'encounter') continue;
      // 1回ずつ見せた進行と遭遇は、知らせとして繰り返さない
      if (walks && (e.kind == 'progress' || e.kind == 'encounter')) continue;
      if (BattleCutIn.forPhase(e) case final value?) {
        if (e.kind == 'phase' && e.tags.first == 'Encounter') {
          opened = true;
          cutIn(
            BattleCutIn.opening(
              status,
              lines: lines,
              announced: gathered || walks,
            ),
          );
        }
        cutIn(value);
        // 行動順ロールは、全員のアイコンの上でも一度に転がす
        for (final dice in value.dice) {
          if (!status.actors.any((a) => a.id == dice.actorId)) continue;
          out.add(
            BattleCallout(
              id: ++_id,
              text: '',
              tone: BattleTone.neutral,
              actorId: dice.actorId,
              step: step,
              dice: dice,
            ),
          );
        }
        continue;
      }
      // ドロップは、戦場に出すリザルトの中でまとめて見せる（知らせとして二重に出さない）
      if (e.kind == 'drop' && status.resultPhase) continue;
      // だれの行動かは、エネミーも味方も、行動の前に見せる
      if (BattleCutIn.forTurn(e, status, _phase) case final value?) {
        cutIn(value);
        continue;
      }
      if (!e.isPhaseNotice && !e.isInjury && afterCutIn) {
        step++;
        afterCutIn = false;
      }
      if (e.kind == 'roll' || e.kind == 'skill') {
        final sameAction = e.kind == 'skill' && starter == 'roll:${e.actorId}';
        if (starter != null && !sameAction) step++;
        starter = '${e.kind}:${e.actorId}';
        paid = '';
      }
      // 消費は、その行動の発動ロール・スキルと一緒に見せる。
      // 発動ロールの無い行動では、スキルより先に届く（そのときは、ここから行動が始まる）。
      if (e.kind == 'cost') {
        final joins =
            (starter == 'roll:${e.actorId}' || starter == 'skill:${e.actorId}') &&
            paid != e.actorId;
        if (!joins) {
          if (starter != null) step++;
          starter = 'roll:${e.actorId}';
        }
        paid = e.actorId;
        if (e.actorId.isEmpty || e.costs.isEmpty) continue;
        out.add(
          BattleCallout(
            id: ++_id,
            text: '',
            tone: BattleTone.neutral,
            actorId: e.actorId,
            step: step,
            costs: e.costs,
          ),
        );
        continue;
      }
      // フェーズの移行と行動順の知らせは、上の帯に出す（戦場の知らせには重ねない）。
      // 重症ロールの結果は、画面の側が窓で出す。
      if (e.isPhaseNotice || e.isInjury) continue;
      // 攻撃を受けた出来事は、受けた人のアイコンの上に衝撃を出す（文字の知らせにはしない）。
      if (e.kind == 'hit') {
        if (e.actorId.isEmpty) continue;
        out.add(
          BattleCallout(
            id: ++_id,
            text: '',
            tone: BattleTone.neutral,
            actorId: e.actorId,
            impact: e.text == '魔法' ? BattleImpact.magic : BattleImpact.physical,
            step: step,
            amount: e.amount,
            cue: BattleCue.forEvent(e),
          ),
        );
        continue;
      }
      // 回復・付いた状態・戦闘不能は、受けた人の上に演出だけを出す（文字の知らせにはしない）。
      if (e.kind == 'heal' || e.kind == 'state' || e.kind == 'down') {
        final cue = BattleCue.forEvent(e);
        if (e.actorId.isEmpty || cue == null) continue;
        out.add(
          BattleCallout(
            id: ++_id,
            text: '',
            tone: BattleTone.neutral,
            actorId: e.actorId,
            step: step,
            cue: cue,
          ),
        );
        continue;
      }
      // ACT が増えた知らせは戦場の上に出し、アイコンの数字も同じところで変える。
      if (e.actGain != 0 && e.actorId.isNotEmpty) {
        out.add(
          BattleCallout(
            id: ++_id,
            text: '',
            tone: BattleTone.neutral,
            actorId: e.actorId,
            step: step,
            actGain: e.actGain,
          ),
        );
      }
      // スキルと接近は、その人の上に出す。遭遇・進行・ドロップは戦場の上の知らせ。
      final onActor =
          (e.kind == 'skill' || e.kind == 'roll' || e.kind == 'approach') &&
          e.actorId.isNotEmpty;
      out.add(
        BattleCallout(
          id: ++_id,
          text: e.text,
          tone: toneOf(e),
          actorId: onActor ? e.actorId : '',
          step: step,
          roll: e.kind == 'skill' || e.kind == 'roll' ? e.roll : null,
          rollTarget: e.kind == 'skill' || e.kind == 'roll' ? e.target : null,
          cue: e.kind == 'skill' && onActor ? BattleCue.forEvent(e) : null,
          approach: e.kind == 'approach' && onActor,
        ),
      );
    }
    _seenSeq = latest;
    return out;
  }

  /// 出目と、現れたエネミーだけの進行の知らせ（一覧に出るので、重ねて出さない）。
  static final _plainRoll = RegExp(
    r'(進行\d+/\d+ 1d100\(\d+\)|が現れました。)$|^(✥|>>)',
  );

  /// 出来事の見え方。
  static BattleTone toneOf(BattleEvent e) => switch (e.kind) {
    'skill' || 'roll' when e.ok == true => BattleTone.success,
    'skill' || 'roll' when e.ok == false => BattleTone.failure,
    'encounter' || 'drop' => BattleTone.alert,
    _ => BattleTone.neutral,
  };
}

/// 届いた出来事を再生し始めるまでの待ち（fresh と同じ順）。
/// 行動ごとに stepGap ずつ間を空ける。発動ロールのある行動では、攻撃の動き・受けたダメージ・接近を
/// サイコロが止まってから（afterRoll の後に）出し、その分だけ後の行動も遅らせる。
List<Duration> playbackDelays(
  List<BattleCallout> fresh, {
  required Duration stepGap,
  required Duration afterRoll,
}) {
  final (:start, :rolled) = _stepStarts(fresh, stepGap, afterRoll);
  return [
    for (final c in fresh)
      start[c.step]! +
          (c.dice != null
              ? BattleCutIn.diceDelay
              : _waitsForRoll(c) && rolled.contains(c.step)
              ? afterRoll
              : Duration.zero),
  ];
}

/// 同じ行動の発動ロールのサイコロが止まってから見せるもの（消費は、宣言した直後に見せる）。
bool _waitsForRoll(BattleCallout c) =>
    c.roll == null && c.cutIn == null && c.dice == null && c.costs.isEmpty;

/// 行動の結果（ダメージ・回復の数字と、HP の変化）を見せ始めるまでの待ち。
/// 最後の行動に発動ロールがあれば、そのサイコロが止まってから見せる。
Duration resultDelay(
  List<BattleCallout> fresh, {
  required Duration stepGap,
  required Duration afterRoll,
}) {
  if (fresh.isEmpty) return Duration.zero;
  final (:start, :rolled) = _stepStarts(fresh, stepGap, afterRoll);
  // 開始アニメがあるときは、最後に誰かが行動したところで見せる（誰も行動していなければ、すぐに見せる）
  final acted = [
    for (final c in fresh)
      if (c.actorId.isNotEmpty && c.dice == null) c.step,
  ];
  if (acted.isEmpty && fresh.any((c) => c.cutIn != null)) return Duration.zero;
  final last = (acted.isEmpty ? start.keys : acted).reduce(
    (a, b) => a > b ? a : b,
  );
  return start[last]! + (rolled.contains(last) ? afterRoll : Duration.zero);
}

/// 行動ごとの再生の始まり（行動の番号 → 待ち）と、発動ロールのある行動の番号。
({Map<int, Duration> start, Set<int> rolled}) _stepStarts(
  List<BattleCallout> fresh,
  Duration stepGap,
  Duration afterRoll,
) {
  final steps = {for (final c in fresh) c.step}.toList()..sort();
  final rolled = {
    for (final c in fresh)
      if (c.roll != null) c.step,
  };
  final hit = {
    for (final c in fresh)
      if (_waitsForRoll(c)) c.step,
  };
  final cutIns = {
    for (final c in fresh)
      if (c.cutIn case final cutIn?) c.step: cutIn.duration,
  };
  final start = <int, Duration>{};
  var at = Duration.zero;
  var previous = 0;
  for (final step in steps) {
    // 前の行動から、行動の番号の差だけ間を空ける（今までと同じ間隔）
    // 開始アニメの次は、アニメが終わってから始める。
    if (start.isNotEmpty) {
      at += (cutIns[previous] ?? stepGap) + stepGap * (step - previous - 1);
    }
    start[step] = at;
    if (rolled.contains(step) && hit.contains(step)) at += afterRoll;
    previous = step;
  }
  return (start: start, rolled: rolled);
}
