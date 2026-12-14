/// バトルの演出の決め方と描き方。
///
/// 出来事（BattleEvent）の種類と、スキルのカテゴリー（tags）から、表（下の battle*Rules）を上から順に見て
/// 「動き・形・色」を決める。新しいカテゴリーや演出を足すときは、表に1行足すだけでよい
/// （個々のスキルの名前は見ない）。Bot は見た目を決めず、カテゴリーだけを送る。
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/battle_status.dart';

/// 肖像（アイコン）の動き。
enum BattleCueMotion {
  none,

  /// 戦場の中央へ踏み込んで戻る（近接の攻撃）。
  lunge,

  /// ふわりと浮いて光る（魔法・唄など）。
  cast,

  /// 反動で少し下がる（弓・投げるもの）。
  shoot,

  /// 横へひらりとかわす（〈回避〉）。
  dodge,

  /// 身構えて受け止める（〈防御〉）。
  guard,

  /// 小さく弾む（回復・良い状態）。
  hop,

  /// 小刻みに震える（悪い状態）。
  shiver,

  /// がくっと肩を落とす（失敗）。
  slump,

  /// 崩れ落ちる（戦闘不能）。
  collapse,
}

/// 肖像の上に重ねる光の形。
enum BattleCueShape {
  none,

  /// 広がる輪（判定の無いスキル・その他の成功）。
  ring,

  /// 回る魔法陣。
  circle,

  /// 中央へ飛ぶ光の筋（射撃）。
  streak,

  /// 踏み込みの弧（近接の攻撃）。
  swing,

  /// 残像と風の線（回避）。
  wind,

  /// 盾（防御）。
  shield,

  /// 立ちのぼるきらめき（回復）。
  sparkle,

  /// 上向きの矢印（良い状態）。
  arrowsUp,

  /// 下向きの矢印（悪い状態）。
  arrowsDown,

  /// しぼむ煙（失敗）。
  puff,

  /// 暗く沈んで散る（戦闘不能）。
  fall,

  /// 音符（唄・演芸）。
  notes,
}

/// 1つの出来事の演出。
class BattleCue {
  const BattleCue({
    this.motion = BattleCueMotion.none,
    this.shape = BattleCueShape.none,
    this.color = battleCueNeutral,
    this.outcome = false,
    this.label = '',
    this.good = true,
  });

  final BattleCueMotion motion;
  final BattleCueShape shape;
  final Color color;

  /// 行動の結果として受けた人に出るもの（回復・状態・戦闘不能）。発動ロールのサイコロが止まってから出す。
  final bool outcome;

  /// 肖像の上に小さく出す文字（付いた状態の名前など）。
  final String label;

  /// 受けた人にとって良いことか（文字の色に使う）。
  final bool good;

  bool get isEmpty =>
      motion == BattleCueMotion.none &&
      shape == BattleCueShape.none &&
      label.isEmpty;

  /// 出来事から演出を決める。演出の無い出来事は null。
  static BattleCue? forEvent(BattleEvent e) {
    final tags = e.tags;
    final cue = switch (e.kind) {
      'skill' => _forSkill(e, tags),
      // 攻撃を受けた：色は属性、形は斬撃か破裂（衝撃そのものは別の部品が描く）
      'hit' => BattleCue(
        shape: _hasAny(tags, const ['物理']) && !_hasAny(tags, const ['魔法'])
            ? BattleCueShape.swing
            : BattleCueShape.ring,
        color: battleCueColor(
          tags,
          fallback: e.text == '魔法' ? battleCueMagic : battleCuePhysical,
        ),
      ),
      'heal' => const BattleCue(
        motion: BattleCueMotion.hop,
        shape: BattleCueShape.sparkle,
        color: battleCueHeal,
        outcome: true,
      ),
      'state' => BattleCue(
        motion: e.ok == false ? BattleCueMotion.shiver : BattleCueMotion.hop,
        shape: e.ok == false
            ? BattleCueShape.arrowsDown
            : BattleCueShape.arrowsUp,
        color: e.ok == false ? battleCueDebuff : battleCueBuff,
        outcome: true,
        label: e.text,
        good: e.ok != false,
      ),
      'down' => const BattleCue(
        motion: BattleCueMotion.collapse,
        shape: BattleCueShape.fall,
        color: battleCueDown,
        outcome: true,
        good: false,
      ),
      _ => null,
    };
    return cue == null || cue.isEmpty ? null : cue;
  }

  static BattleCue? _forSkill(BattleEvent e, List<String> tags) {
    // 古い Bot はカテゴリーを送らないので、〈回避〉〈防御〉の印だけを見る
    final all = [
      ...tags,
      if (e.reaction case final r? when !tags.contains(r)) r,
    ];
    if (e.ok == false) {
      return const BattleCue(
        motion: BattleCueMotion.slump,
        shape: BattleCueShape.puff,
        color: battleCueFail,
        good: false,
      );
    }
    if (all.isEmpty) return null;
    for (final rule in battleSkillCueRules) {
      if (!_hasAny(all, rule.any)) continue;
      return BattleCue(
        motion: rule.motion,
        shape: rule.shape,
        color: rule.color ?? battleCueColor(all, fallback: rule.fallback),
      );
    }
    // どの行にも当たらない成功したスキルは、色の付いた輪だけを出す
    return BattleCue(
      shape: BattleCueShape.ring,
      color: battleCueColor(all, fallback: battleCueNeutral),
    );
  }
}

/// カテゴリーのどれかが、言葉のどれかを含むか（「黒魔法 オーラ」のような書き方も拾う）。
bool _hasAny(List<String> tags, List<String> words) =>
    tags.any((t) => words.any(t.contains));

const battleCueNeutral = Color(0xFFFFE9A8);
const battleCuePhysical = Color(0xFFE5303A);
const battleCueMagic = Color(0xFF2F7BEA);
const battleCueHeal = Color(0xFF3CCB7F);
const battleCueBuff = Color(0xFFF2B63C);
const battleCueDebuff = Color(0xFF8E5BD0);
const battleCueDown = Color(0xFF4A3550);
const battleCueFail = Color(0xFF9A93A0);
const battleCueWind = Color(0xFF5EC8E8);

/// 属性・系統ごとの色（上から順に見て、最初に当たったもの）。
const battleCueColorRules = <(List<String>, Color)>[
  (['火精', '火属性', '炎'], Color(0xFFF2672E)),
  (['水精', '水属性'], Color(0xFF3F8FEA)),
  (['風精', '風属性'], Color(0xFF49C58B)),
  (['電精', '電属性', '雷'], Color(0xFFF2CB2E)),
  (['冷精', '冷属性', '氷'], Color(0xFF6FD6F0)),
  (['土精', '土属性', '地面'], Color(0xFFB98A4E)),
  (['神聖術', '光属性', 'スターライト', '蘇生'], Color(0xFFF7D774)),
  (['黒魔法', '闇属性', '死霊術', '禁呪', '魔神魔法'], Color(0xFF8E5BD0)),
  (['唄詠', '演芸'], Color(0xFFF27BB0)),
  (['オーラ'], Color(0xFFF2A53C)),
  (['魔法', '魔眼', '錬金術'], battleCueMagic),
  (['物理', '弓術'], battleCuePhysical),
];

/// カテゴリーから色を決める。当たるものが無ければ fallback。
Color battleCueColor(List<String> tags, {required Color fallback}) {
  for (final (words, color) in battleCueColorRules) {
    if (_hasAny(tags, words)) return color;
  }
  return fallback;
}

/// スキルを使った人の演出の決まり（上から順に見て、最初に当たったもの）。
/// color が null なら、カテゴリーの色（battleCueColorRules）、それも無ければ fallback。
class BattleSkillCueRule {
  const BattleSkillCueRule(
    this.any, {
    this.motion = BattleCueMotion.none,
    this.shape = BattleCueShape.none,
    this.color,
    this.fallback = battleCueNeutral,
  });

  /// このどれかを含むカテゴリーがあれば当たる。
  final List<String> any;
  final BattleCueMotion motion;
  final BattleCueShape shape;
  final Color? color;
  final Color fallback;
}

const battleSkillCueRules = <BattleSkillCueRule>[
  BattleSkillCueRule(
    ['回避', '離脱'],
    motion: BattleCueMotion.dodge,
    shape: BattleCueShape.wind,
    color: battleCueWind,
  ),
  BattleSkillCueRule(
    ['防御'],
    motion: BattleCueMotion.guard,
    shape: BattleCueShape.shield,
    color: battleCueBuff,
  ),
  BattleSkillCueRule(
    ['唄詠', '演芸', '指揮'],
    motion: BattleCueMotion.cast,
    shape: BattleCueShape.notes,
  ),
  BattleSkillCueRule(
    ['弓術', '魔法矢'],
    motion: BattleCueMotion.shoot,
    shape: BattleCueShape.streak,
    fallback: battleCuePhysical,
  ),
  BattleSkillCueRule(
    ['魔法', '神聖術', '魔眼', '錬金術', '召喚', '封印', '設置'],
    motion: BattleCueMotion.cast,
    shape: BattleCueShape.circle,
    fallback: battleCueMagic,
  ),
  BattleSkillCueRule(
    ['攻撃', '物理', '忍殺'],
    motion: BattleCueMotion.lunge,
    shape: BattleCueShape.swing,
    fallback: battleCuePhysical,
  ),
  BattleSkillCueRule(
    ['移動', 'パルクール', 'クライミング', '隠密'],
    motion: BattleCueMotion.hop,
    shape: BattleCueShape.wind,
    color: battleCueWind,
  ),
];

/// 演出の進み具合（0〜1）。delay の間は 0 のまま待つ。
double _afterDelay(double t, Duration delay, Duration length) {
  final total = (delay + length).inMilliseconds;
  final start = delay.inMilliseconds / total;
  return ((t - start) / (1 - start)).clamp(0.0, 1.0).toDouble();
}

/// 演出の長さと待ち。
abstract final class BattleCueTiming {
  /// サイコロが止まるまでの待ち（発動ロールのある行動）。
  static const afterRoll = Duration(milliseconds: 750);

  /// 動きと光の長さ。
  static const length = Duration(milliseconds: 800);
}

/// 肖像の動き（攻撃を受けた揺れと、演出の動き）。
///
/// 動きが始まっても終わっても、肖像の上の部品の並びは変えない（並びが変わると肖像の画像が
/// 作り直され、Web 版ではアイコンが一瞬消えてチラつくため）。動きは番号（[shakeId]・[cueId]）が
/// 変わったときに、最初から流し直す。揺れがあれば揺れを優先する。
class BattlePortraitMotion extends StatefulWidget {
  const BattlePortraitMotion({
    super.key,
    required this.child,
    this.shakeId,
    this.cueId,
    this.motion = BattleCueMotion.none,
    this.delay = Duration.zero,
    this.away = 1,
  });

  final Widget child;

  /// 攻撃を受けた揺れの番号（新しい揺れほど変わる）。無ければ null。
  final int? shakeId;

  /// 演出の動きの番号と、その動き。
  final int? cueId;
  final BattleCueMotion motion;

  /// 動き始めるまでの待ち（サイコロが止まるまで）。
  final Duration delay;

  /// 戦場の中央から離れる向き（下の列は 1、上の列は -1）。
  final double away;

  /// 攻撃を受けた揺れの長さ。
  static const shakeLength = Duration(milliseconds: 600);

  @override
  State<BattlePortraitMotion> createState() => _BattlePortraitMotionState();
}

class _BattlePortraitMotionState extends State<BattlePortraitMotion>
    with TickerProviderStateMixin {
  late final _shake = AnimationController(
    vsync: this,
    duration: BattlePortraitMotion.shakeLength,
    value: 1,
  );
  late final _cue = AnimationController(vsync: this, value: 1);
  late final _both = Listenable.merge([_shake, _cue]);

  var _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 最初の1回だけ、出来たときの動きを始める（画面の設定は initState では読めない）
    if (!_started) {
      _started = true;
      _restart(null);
    }
  }

  @override
  void didUpdateWidget(BattlePortraitMotion old) {
    super.didUpdateWidget(old);
    _restart(old);
  }

  void _restart(BattlePortraitMotion? old) {
    final calm = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.shakeId != null && widget.shakeId != old?.shakeId && !calm) {
      _shake.forward(from: 0);
    }
    // 揺れているあいだは、演出の動きは出さない（揺れを優先する）
    if (widget.shakeId == null &&
        widget.cueId != null &&
        widget.cueId != old?.cueId &&
        widget.motion != BattleCueMotion.none &&
        !calm) {
      _cue.duration = widget.delay + BattleCueTiming.length;
      _cue.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _shake.dispose();
    _cue.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _both,
    child: widget.child,
    builder: (context, child) {
      var matrix = Matrix4.identity();
      if (_shake.isAnimating) {
        // 攻撃を受けたと分かるよう、大きく揺らす（少し縦にも揺れる）
        final t = _shake.value;
        matrix = Matrix4.translationValues(
          math.sin(t * math.pi * 7) * 11 * (1 - t),
          math.cos(t * math.pi * 9) * 3 * (1 - t),
          0,
        );
      } else if (_cue.isAnimating) {
        final t = _afterDelay(_cue.value, widget.delay, BattleCueTiming.length);
        if (t > 0 && t < 1) {
          final (offset, angle, scale) = battleCuePose(
            widget.motion,
            t,
            widget.away,
          );
          matrix = Matrix4.translationValues(offset.dx, offset.dy, 0)
            ..rotateZ(angle)
            ..scaleByDouble(scale, scale, 1, 1);
        }
      }
      // 動いていないときも同じ Transform を通す（部品の並びを変えない）
      return Transform(
        transform: matrix,
        alignment: Alignment.center,
        child: child,
      );
    },
  );
}

/// 動きの途中（t は 0〜1）の、位置・傾き・大きさ。
(Offset, double, double) battleCuePose(
  BattleCueMotion motion,
  double t,
  double away,
) {
  // すばやく出て、ゆっくり戻る（0→1→0）
  double strike(double peak) => t < peak
      ? Curves.easeOutCubic.transform(t / peak)
      : 1 - Curves.easeInOutCubic.transform((t - peak) / (1 - peak));
  final fade = 1 - t;
  switch (motion) {
    case BattleCueMotion.none:
      return (Offset.zero, 0, 1);
    case BattleCueMotion.lunge:
      final out = strike(.22);
      return (Offset(0, -away * 20 * out), 0, 1 + .08 * out);
    case BattleCueMotion.cast:
      final rise = math.sin(math.pi * t);
      return (
        Offset(0, -5 * rise),
        0,
        1 + .07 * rise + .02 * math.sin(t * math.pi * 6) * fade,
      );
    case BattleCueMotion.shoot:
      final out = strike(.15);
      return (Offset(0, away * 8 * out), 0, 1 - .04 * out);
    case BattleCueMotion.dodge:
      final out = strike(.3);
      final hop = math.sin(math.pi * (t / .6).clamp(0.0, 1.0));
      return (Offset(30 * out, -away * 7 * hop), .22 * out, 1);
    case BattleCueMotion.guard:
      final brace = t < .25
          ? Curves.easeOut.transform(t / .25)
          : 1 - Curves.easeOutBack.transform((t - .25) / .75);
      final jolt = math.sin(t * math.pi * 6) * 2.5 * fade;
      return (Offset(jolt, away * 5 * brace), 0, 1 - .1 * brace);
    case BattleCueMotion.hop:
      final hop = math.sin(t * math.pi * 2).abs() * fade;
      return (Offset(0, -9 * hop), 0, 1 + .04 * hop);
    case BattleCueMotion.shiver:
      return (Offset(math.sin(t * math.pi * 14) * 3.5 * fade, 0), 0, 1);
    case BattleCueMotion.slump:
      final droop = math.sin(math.pi * t);
      return (Offset(0, 4 * droop), -.14 * droop, 1 - .05 * droop);
    case BattleCueMotion.collapse:
      final drop = strike(.35);
      return (
        Offset(math.sin(t * math.pi * 5) * 3 * fade, 7 * drop),
        .32 * drop,
        1 - .08 * drop,
      );
  }
}

/// 肖像の上に重ねる光。終わると何も描かない。
class BattleCueOverlay extends StatelessWidget {
  const BattleCueOverlay({
    super.key,
    required this.cue,
    required this.portrait,
    required this.overhang,
    this.delay = Duration.zero,
    this.away = 1,
  });

  final BattleCue cue;

  /// 肖像の直径と、その外へはみ出す幅。
  final double portrait;
  final double overhang;
  final Duration delay;
  final double away;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: delay + BattleCueTiming.length,
        builder: (context, value, _) => CustomPaint(
          size: Size.square(portrait + overhang * 2),
          painter: _CuePainter(
            t: _afterDelay(value, delay, BattleCueTiming.length),
            shape: cue.shape,
            color: cue.color,
            away: away,
            r: portrait / 2,
          ),
        ),
      ),
    );
  }
}

class _CuePainter extends CustomPainter {
  const _CuePainter({
    required this.t,
    required this.shape,
    required this.color,
    required this.away,
    required this.r,
  });

  final double t;
  final BattleCueShape shape;
  final Color color;
  final double away;

  /// 肖像の半径。
  final double r;

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final c = size.center(Offset.zero);
    final fade = (1 - t).clamp(0.0, 1.0).toDouble();
    final grow = Curves.easeOutCubic.transform(t);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    // 中央の側（攻撃の行く向き・来る向き）
    final front = Offset(0, -away);

    switch (shape) {
      case BattleCueShape.none:
        return;

      case BattleCueShape.ring:
        canvas.drawCircle(
          c,
          r + 2 + 16 * grow,
          stroke
            ..strokeWidth = 4 * fade + 1
            ..color = color.withValues(alpha: .9 * fade),
        );
        canvas.drawCircle(
          c,
          r + 1,
          Paint()..color = Colors.white.withValues(alpha: .35 * fade * fade),
        );

      case BattleCueShape.circle:
        // 回る二重の輪と、輪の上の印。最後に外へ広がって消える。
        final pop = Curves.easeOutBack.transform((t / .35).clamp(0.0, 1.0));
        final radius = (r + 9) * pop + 8 * math.max(0, t - .7) / .3;
        canvas.drawCircle(
          c,
          r + 1,
          Paint()..color = color.withValues(alpha: .28 * fade),
        );
        stroke.color = color.withValues(alpha: .95 * fade);
        canvas.drawCircle(c, radius, stroke..strokeWidth = 2.2);
        canvas.drawCircle(c, radius - 5, stroke..strokeWidth = 1);
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(t * 2.4);
        final mark = Paint()..color = Colors.white.withValues(alpha: fade);
        for (var i = 0; i < 6; i++) {
          canvas.drawCircle(Offset(radius, 0), i.isEven ? 2.6 : 1.6, mark);
          canvas.drawLine(
            Offset(radius - 5, 0),
            Offset(radius - 10, 0),
            stroke..strokeWidth = 1.2,
          );
          canvas.rotate(math.pi / 3);
        }
        canvas.restore();
        // 立ちのぼる光の粒
        for (var i = 0; i < 5; i++) {
          final x = c.dx + (i - 2) * 9.0;
          final y = c.dy + r - (r * 2 + 10) * ((t + i * .13) % 1);
          canvas.drawCircle(
            Offset(x, y),
            1.8,
            Paint()..color = Colors.white.withValues(alpha: .9 * fade),
          );
        }

      case BattleCueShape.streak:
        // 中央へ飛ぶ光の筋（真ん中が先に、左右が少し遅れて）
        for (final (i, dx) in const [0.0, -9.0, 9.0].indexed) {
          final p = ((t - i * .07) / .45).clamp(0.0, 1.0).toDouble();
          if (p <= 0 || p >= 1) continue;
          final head = c + front * (r - 4 + (r + 26) * p) + Offset(dx, 0);
          final tail = head - front * (i == 0 ? 20.0 : 13.0);
          canvas.drawLine(
            tail,
            head,
            stroke
              ..strokeWidth = i == 0 ? 3.5 : 2.2
              ..color = color.withValues(alpha: .95 * (1 - p * .5)),
          );
          canvas.drawCircle(
            head,
            i == 0 ? 2.6 : 1.8,
            Paint()..color = Colors.white.withValues(alpha: 1 - p * .5),
          );
        }

      case BattleCueShape.swing:
        // 踏み込んだ先に残る弧
        final p = Curves.easeOutCubic.transform((t / .4).clamp(0.0, 1.0));
        final rect = Rect.fromCircle(center: c + front * 6, radius: r + 10);
        final mid = math.atan2(front.dy, front.dx);
        const sweep = 2.2;
        for (final (width, tone) in [
          (6.0 * fade + 1, color.withValues(alpha: .85 * fade)),
          (2.2 * fade + .5, Colors.white.withValues(alpha: fade)),
        ]) {
          canvas.drawArc(
            rect,
            mid - sweep / 2,
            sweep * p,
            false,
            stroke
              ..strokeWidth = width
              ..color = tone,
          );
        }

      case BattleCueShape.wind:
        // 元の位置に残る残像（薄い輪が2つ、遅れて消える）と、横へ流れる風の線
        for (final (i, lag) in const [0.0, .12].indexed) {
          final life = (1 - (t - lag) / .55).clamp(0.0, 1.0).toDouble();
          if (t < lag || life <= 0) continue;
          final at = c + Offset(9.0 * i, 0);
          canvas.drawCircle(
            at,
            r,
            Paint()..color = Colors.white.withValues(alpha: .38 * life),
          );
          canvas.drawCircle(
            at,
            r,
            stroke
              ..strokeWidth = 2
              ..color = color.withValues(alpha: .8 * life),
          );
        }
        final sweep = Curves.easeOutCubic.transform((t / .5).clamp(0.0, 1.0));
        stroke.color = color.withValues(alpha: .9 * fade);
        for (final (i, dy) in const [-16.0, -4.0, 9.0, 19.0].indexed) {
          final length = (i.isEven ? 30.0 : 20.0) * (1 - t * .5);
          final x = c.dx - r - 6 + (r * 2 + 18) * sweep - i * 5;
          canvas.drawLine(
            Offset(x - length, c.dy + dy),
            Offset(x, c.dy + dy),
            stroke..strokeWidth = (i.isEven ? 3 : 2) * fade + .5,
          );
        }

      case BattleCueShape.shield:
        // 盾：攻撃の来る側に出て、強く光ってから消える。火花は中央の側へ散る。
        final pop = Curves.easeOutBack.transform((t / .3).clamp(0.0, 1.0));
        final at = c + front * 4;
        final flash = (1 - t / .4).clamp(0.0, 1.0).toDouble();
        canvas.drawCircle(
          c,
          r + 5 + 4 * pop,
          stroke
            ..strokeWidth = 4 * fade + 1
            ..color = color.withValues(alpha: .95 * fade),
        );
        if (flash > 0) {
          canvas.drawCircle(
            c,
            r + 2,
            Paint()..color = Colors.white.withValues(alpha: .5 * flash),
          );
        }
        final w = 30.0 * pop, h = 36.0 * pop;
        if (w > 1) {
          final path = Path()
            ..moveTo(at.dx, at.dy - h / 2)
            ..quadraticBezierTo(
              at.dx + w * .35,
              at.dy - h * .38,
              at.dx + w / 2,
              at.dy - h * .36,
            )
            ..quadraticBezierTo(
              at.dx + w * .52,
              at.dy + h * .2,
              at.dx,
              at.dy + h / 2,
            )
            ..quadraticBezierTo(
              at.dx - w * .52,
              at.dy + h * .2,
              at.dx - w / 2,
              at.dy - h * .36,
            )
            ..quadraticBezierTo(
              at.dx - w * .35,
              at.dy - h * .38,
              at.dx,
              at.dy - h / 2,
            )
            ..close();
          canvas.drawPath(
            path,
            Paint()..color = color.withValues(alpha: .78 * fade),
          );
          canvas.drawPath(
            path,
            stroke
              ..strokeWidth = 2.5
              ..strokeJoin = StrokeJoin.round
              ..color = Colors.white.withValues(alpha: fade),
          );
        }
        stroke.color = Colors.white.withValues(alpha: fade);
        final mid = math.atan2(front.dy, front.dx);
        for (var i = 0; i < 5; i++) {
          final angle = mid + (i - 2) * .42;
          final direction = Offset(math.cos(angle), math.sin(angle));
          canvas.drawLine(
            c + direction * (r + 4 + 16 * grow),
            c + direction * (r + 10 + 26 * grow),
            stroke..strokeWidth = (i.isEven ? 3.5 : 2.5) * fade + .5,
          );
        }

      case BattleCueShape.sparkle:
        // やわらかい光と、立ちのぼる十字のきらめき
        canvas.drawCircle(
          c,
          r + 6,
          Paint()..color = color.withValues(alpha: .3 * math.sin(math.pi * t)),
        );
        for (var i = 0; i < 7; i++) {
          final p = (t * 1.15 + i * .11) % 1;
          final x = c.dx + math.sin(i * 2.4) * (r + 2);
          final y = c.dy + r - (r * 2 + 18) * p;
          final s = (i.isEven ? 5.0 : 3.5) * math.sin(math.pi * p) * fade;
          if (s <= .3) continue;
          stroke
            ..strokeWidth = 1.8
            ..color = (i % 3 == 0 ? Colors.white : color).withValues(
              alpha: fade,
            );
          canvas.drawLine(Offset(x - s, y), Offset(x + s, y), stroke);
          canvas.drawLine(Offset(x, y - s), Offset(x, y + s), stroke);
        }

      case BattleCueShape.arrowsUp:
      case BattleCueShape.arrowsDown:
        // 矢印が3つ、上（下）へ流れる
        final dir = shape == BattleCueShape.arrowsUp ? -1.0 : 1.0;
        canvas.drawCircle(
          c,
          r + 3,
          stroke
            ..strokeWidth = 3 * fade + .5
            ..color = color.withValues(alpha: .8 * fade),
        );
        for (final (i, dx) in const [-15.0, 0.0, 15.0].indexed) {
          final p = ((t - i * .1) / .7).clamp(0.0, 1.0).toDouble();
          if (p <= 0 || p >= 1) continue;
          final at = Offset(c.dx + dx, c.dy - dir * (r - (r * 2 + 12) * p));
          final life = math.sin(math.pi * p);
          final path = Path()
            ..moveTo(at.dx - 6, at.dy - dir * 5)
            ..lineTo(at.dx, at.dy + dir * 2)
            ..lineTo(at.dx + 6, at.dy - dir * 5);
          canvas.drawPath(
            path,
            stroke
              ..strokeWidth = 4.5
              ..strokeJoin = StrokeJoin.round
              ..color = Colors.white.withValues(alpha: life),
          );
          canvas.drawPath(
            path,
            stroke
              ..strokeWidth = 2.6
              ..color = color.withValues(alpha: life),
          );
        }

      case BattleCueShape.puff:
        // しぼむ煙（灰色の丸が広がりながら消える）
        for (var i = 0; i < 4; i++) {
          final angle = -math.pi / 2 + (i - 1.5) * .7;
          final at =
              c +
              Offset(math.cos(angle), math.sin(angle)) * (r * .7 + 14 * grow);
          canvas.drawCircle(
            at,
            5 + 5 * grow,
            Paint()..color = color.withValues(alpha: .55 * fade),
          );
        }

      case BattleCueShape.fall:
        // 肖像が暗く沈み、かけらが下へ散る
        canvas.drawCircle(
          c,
          r + 1,
          Paint()..color = color.withValues(alpha: .6 * math.sin(math.pi * t)),
        );
        canvas.drawCircle(
          c,
          (r + 18) * (1 - grow) + r * grow,
          stroke
            ..strokeWidth = 3
            ..color = color.withValues(alpha: .9 * fade),
        );
        for (var i = 0; i < 6; i++) {
          final x = c.dx + (i - 2.5) * 9;
          final y = c.dy + r * .4 + (14 + i % 3 * 6) * t * t * 2;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(t * 5 + i);
          canvas.drawRect(
            Rect.fromCenter(center: Offset.zero, width: 5, height: 3),
            Paint()..color = color.withValues(alpha: fade),
          );
          canvas.restore();
        }

      case BattleCueShape.notes:
        // 音符が左右に揺れながら上へ
        canvas.drawCircle(
          c,
          r + 3 + 8 * grow,
          stroke
            ..strokeWidth = 2.5 * fade + .5
            ..color = color.withValues(alpha: .8 * fade),
        );
        for (var i = 0; i < 3; i++) {
          final p = ((t - i * .14) / .72).clamp(0.0, 1.0).toDouble();
          if (p <= 0 || p >= 1) continue;
          final life = math.sin(math.pi * p);
          final x = c.dx + (i - 1) * 17 + math.sin(p * 7 + i) * 4;
          final y = c.dy - r * .2 - (r + 14) * p;
          final ink = Paint()..color = color.withValues(alpha: life);
          canvas.drawOval(
            Rect.fromCenter(center: Offset(x, y), width: 7, height: 5.4),
            ink,
          );
          canvas.drawLine(
            Offset(x + 3, y),
            Offset(x + 3, y - 12),
            stroke
              ..strokeWidth = 1.8
              ..color = color.withValues(alpha: life),
          );
          canvas.drawLine(
            Offset(x + 3, y - 12),
            Offset(x + 8, y - 9),
            stroke..strokeWidth = 2.2,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_CuePainter old) =>
      old.t != t ||
      old.shape != shape ||
      old.color != color ||
      old.away != away;
}
