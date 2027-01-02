import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import 'battle_cue.dart';
import 'battle_events.dart';
import 'battle_dice.dart';
import 'battle_face.dart';
import 'battle_floats.dart';

export 'battle_face.dart';

// 戦場の色。エネミーは紫、味方は苺色、行動できる人は金色、ダメージは赤、回復は緑。
// 資源は HP 苺・SP 琥珀・SAN 空色・MP 藤色で分ける。
const _plum = Color(0xFFE5A1D3);
const _plumDeep = Color(0xFFC477B6);
const _lavender = Color(0xFFB58DD6);
const _amber = Color(0xFFF3AA82);
const _sky = Color(0xFF5E9BD1);
const _gold = Color(0xFFFFE5C5);
const _damage = Color(0xFFC8254F);

/// HP のゲージ。スキンに関わらず同じ色にする（黒のスキンでアクセント色にすると、バーが黒く沈むため）。
/// エネミーは、空の部分（淡い桃色）と見分けられるように、はっきりした赤紫にする。
const _hpAlly = Color(0xFFF0709A);
const _hpEnemy = Color(0xFFDB79D2);
const _heal = Color(0xFF2E9C73);
// 攻撃を受けたときの衝撃。〈物理〉は赤、〈魔法〉は青。
const _impactPhysical = Color(0xFFE5303A);
const _impactMagic = Color(0xFF2F7BEA);

/// 戦場の1体（丸い肖像・名前・資源のゲージ）。エネミーは紫、味方は苺色。
/// 味方は Discord のアイコン、エネミーはエネミーのアイコンを出し、アイコンが無いときは頭文字の丸にする。
/// 資源（HP・SAN・SP・MP の順）は、持っているものをすべて2列のゲージで出す。
class BattleUnit extends StatelessWidget {
  const BattleUnit({
    super.key,
    required this.actor,
    this.width = 104,
    this.active = false,
    this.acting = false,
    this.floats = const [],
    this.callouts = const [],
    this.lastRoll,
    this.onLongPress,
  });

  /// 《接近》状態のとき、アイコンが前へ出る幅。ふだんは、この分だけ後ろに下がっている。
  static const double stepForward = 16;

  /// アイコンの頭の上に空ける高さ。スキル名とダイスを、アイコンに重ねずに出すため。
  static const double _headroom = 38;

  /// 長押ししたとき（ステータスの窓を開く）。
  final VoidCallback? onLongPress;

  final BattleActor actor;

  /// 1体の幅。画面の幅に合わせて戦場が決める。
  final double width;

  /// 今行動できるか（金色に光る）。
  final bool active;

  /// 今の番の人か（名前の前に三角の印を付けて示す）。
  final bool acting;

  /// この人に出ている数字（HP の増減）。
  final List<BattleFloat> floats;

  /// この人の上に出ている出来事（スキルの発動と成否・接近）。新しいものを1つ出す。
  final List<BattleCallout> callouts;

  /// この人の、最後の発動ロール（演出が終わっても、達成値を残しておく。カウンターを決めるときに見る）。
  final BattleCallout? lastRoll;

  @override
  Widget build(BuildContext context) {
    final enemy = !actor.isAlly;
    final hp = actor.resource('HP');
    // HP が 0（《戦闘不能》）か、《発狂》（SAN が 0）なら、倒れたものとして薄くする
    final defeated =
        (hp != null && hp.value <= 0) ||
        actor.buffs.any((b) => b == '戦闘不能' || b == '発狂');
    final gauges = actor.resources.where((r) => r.name != 'ACT').toList();
    // ダメージ（回復ではない数字）があったとき、肖像を揺らす。最新の数字で揺れ直す。
    final hits = [
      ...floats.where((f) => !f.heal).map((f) => f.id),
      ...callouts.where((c) => c.amount != null).map((c) => -c.id),
    ];
    final portrait = _Portrait(actor: actor, enemy: enemy, active: active);
    // 文字で出す出来事と、衝撃で出す出来事（攻撃を受けた）に分ける。
    final pills = callouts
        .where((c) => !c.isOutcome && c.costs.isEmpty && c.dice == null && c.actGain == 0)
        .toList();
    final dice = callouts.where((c) => c.dice != null).lastOrNull;
    final impacts = callouts.where((c) => c.impact != null).toList();
    // 演出（動きと光）。使った人の分（スキル）と、受けた人の分（回復・状態・戦闘不能）を1つずつ出す。
    final acted = pills.where((c) => c.cue != null).toList();
    final received = callouts
        .where((c) => c.impact == null && (c.cue?.outcome ?? false))
        .toList();
    final actCue = acted.isEmpty ? null : acted.last;
    final gotCue = received.isEmpty ? null : received.last;
    // 肖像の動きは、新しいほう（番号の大きいほう）を使う。
    final moving = actCue == null || (gotCue != null && gotCue.id > actCue.id)
        ? gotCue
        : actCue;
    // サイコロを転がす行動は、止まって成否が分かってから動く（受けた人の分は、画面の側で待ってから届く）。
    Duration delayOf(BattleCallout c) => c.isOutcome || c.roll == null
        ? Duration.zero
        : BattleCueTiming.afterRoll;
    // 中央から離れる向き（下の列は 1、上の列は -1）。
    final away = enemy ? -1.0 : 1.0;
    // 前は戦場の中央の側。エネミー（上の列）は下へ、味方（下の列）は上へ出る。
    final forward = actor.approached;
    final lift = enemy
        ? (forward ? 0.0 : stepForward)
        : (forward ? stepForward : 0.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: onLongPress,
      child: SizedBox(
        width: width,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: _headroom + 88,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.bottomCenter,
                children: [
                  AnimatedPositioned(
                    duration: const Duration(milliseconds: 320),
                    curve: Curves.easeOutBack,
                    bottom: lift,
                    child: Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.center,
                      children: [
                        Opacity(
                          opacity: defeated ? 0.4 : 1,
                          // 受けたダメージがあれば揺れを優先する（防御しても通った分）。
                          // 動きの有無で部品の並びを変えない（アイコンの画像が作り直されてチラつかないように）
                          child: BattlePortraitMotion(
                            shakeId: hits.isEmpty ? null : hits.last,
                            cueId: moving?.id,
                            motion: moving?.cue?.motion ?? BattleCueMotion.none,
                            delay: moving == null
                                ? Duration.zero
                                : delayOf(moving),
                            away: away,
                            child: portrait,
                          ),
                        ),
                        for (final c in [?actCue, ?gotCue])
                          if (c.cue!.shape != BattleCueShape.none)
                            Positioned(
                              key: ValueKey('cueAt${c.id}'),
                              left: -_ImpactBurst.overhang,
                              top: -_ImpactBurst.overhang,
                              right: -_ImpactBurst.overhang,
                              bottom: -_ImpactBurst.overhang,
                              child: BattleCueOverlay(
                                key: ValueKey('cue${c.id}'),
                                cue: c.cue!,
                                portrait: _Portrait._size,
                                overhang: _ImpactBurst.overhang,
                                delay: delayOf(c),
                                away: away,
                              ),
                            ),
                        // ACT（行動に使う大事な値）は、アイコンのすぐ下に付ける。アイコンと一緒に前へ出る。
                        Positioned(
                          left: -24,
                          right: -24,
                          bottom: -_ActBadge.overhang,
                          child: Center(child: _ActBadge(act: actor.act)),
                        ),
                        // 衝撃はアイコンより大きいので、場所を取らずに上に重ねる
                        //（大きさで並びが変わると、アイコンの位置がずれる）。
                        if (impacts.isNotEmpty)
                          Positioned(
                            left: -_ImpactBurst.overhang,
                            top: -_ImpactBurst.overhang,
                            right: -_ImpactBurst.overhang,
                            bottom: -_ImpactBurst.overhang,
                            child: _ImpactBurst(
                              key: ValueKey(impacts.last.id),
                              // 色はスキルの属性（カテゴリー）。分からなければ〈物理〉は赤、〈魔法〉は青。
                              color:
                                  impacts.last.cue?.color ??
                                  (impacts.last.impact == BattleImpact.magic
                                      ? _impactMagic
                                      : _impactPhysical),
                              slash:
                                  impacts.last.impact != BattleImpact.magic,
                            ),
                          ),
                      ],
                    ),
                  ),
                  if (pills.isNotEmpty)
                    Positioned(
                      top: 0,
                      left: -12,
                      right: -12,
                      child: Center(
                        child: _CalloutPill(
                          key: ValueKey(pills.last.id),
                          text: pills.last.text,
                          tone: pills.last.tone,
                        ),
                      ),
                    ),
                  // 発動ロールは、スキル名の下でサイコロを転がして達成値を出す。
                  // 転がし終わった後も、次の発動ロールまで達成値を残す。
                  if (_rolling(pills) ?? lastRoll case final roll?)
                    Positioned(
                      top: 20,
                      left: -16,
                      right: -16,
                      child: Center(
                        child: BattleRollDice(
                          key: ValueKey('roll${roll.id}'),
                          value: roll.roll!,
                          target: roll.rollTarget,
                          ok: switch (roll.tone) {
                            BattleTone.success => true,
                            BattleTone.failure => false,
                            _ => null,
                          },
                          seed: roll.id,
                          animate: _rolling(pills) != null,
                        ),
                      ),
                    ),
                  // 行動順ロールは、全員のアイコンの上でサイコロを転がす。
                  if (dice != null)
                    Positioned(
                      key: ValueKey('diceAt${dice.id}'),
                      top: 20,
                      left: -16,
                      right: -16,
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: BattleRollDice(
                            value: dice.dice!.value,
                            die: dice.dice!.die,
                            seed: dice.id,
                          ),
                        ),
                      ),
                    ),
                  for (final f in floats)
                    Positioned(
                      key: ValueKey('floatAt${f.id}'),
                      top: _headroom + 32,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: _FloatText(
                          key: ValueKey(f.id),
                          text: f.text,
                          color: f.heal ? _heal : _damage,
                        ),
                      ),
                    ),
                  // 消費した ACT は、ゲージの上に浮かべる（減ったことが分かるように）。
                  for (final c in callouts.where((c) => c.costs.isNotEmpty))
                    if ([
                          for (final cost in c.costs.entries)
                            // ほかのリソースは、ゲージが減って見えるので、いちばん大切な ACT だけを文字で出す
                            if (cost.key == 'ACT')
                              'ACT -${formatNumber(cost.value)}',
                        ].join()
                        case final spent when spent.isNotEmpty)
                      Positioned(
                        key: ValueKey('costAt${c.id}'),
                        bottom: -10,
                        left: -20,
                        right: -20,
                        child: Center(
                          child: _FloatText(
                            key: ValueKey('cost${c.id}'),
                            text: spent,
                            color: const Color(0xFFD9530B),
                            size: 17,
                          ),
                        ),
                      ),
                  // 付いた状態の名前は、小さな文字で浮かべる（良いものは金、悪いものは紫）。
                  for (final c in received.where((c) => c.cue!.label.isNotEmpty))
                    Positioned(
                      key: ValueKey('stateAt${c.id}'),
                      top: _headroom + 34,
                      left: -20,
                      right: -20,
                      child: Center(
                        child: _FloatText(
                          key: ValueKey('state${c.id}'),
                          text: c.cue!.label,
                          color: c.cue!.color,
                          size: 13,
                        ),
                      ),
                    ),
                  // 攻撃で受けたダメージは、数字が転がってから決まる。
                  // ダメージの数字は、スキル名やサイコロより手前（一番上）に重ねる。
                  for (final c in impacts.where((c) => c.amount != null))
                    Positioned(
                      // 前の数字が消えても、作り直して転がり直さないよう、外側に鍵を付ける
                      key: ValueKey('damageAt${c.id}'),
                      top: _headroom + 32,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: BattleRollingDamage(
                          key: ValueKey('damage${c.id}'),
                          amount: c.amount!,
                          color: _damage,
                          seed: c.id,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            // アイコンの下に付けた ACT の分だけ空ける。
            const SizedBox(height: 1 + _ActBadge.overhang),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: acting ? _gold : Colors.white.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: enemy ? _plum : AppColors.raspberry,
                  width: 1,
                ),
              ),
              // 長い名前は少し縮めて全部見せる（縮めても入らないときだけ略す）
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: width * 1.25),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (acting)
                        // 文字の「▶」は、端末によって絵文字の四角い印になる
                        Icon(
                          Icons.play_arrow_rounded,
                          // 文字より高くしない（印が付いても、並びの高さを変えない）
                          size: 11,
                          color: AppColors.ink,
                          semanticLabel: '今の番',
                        ),
                      Flexible(
                        child: Text(
                          actor.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.ink,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 3),
            _Gauges(resources: gauges, enemy: enemy),
            const SizedBox(height: 2),
            Text(
              actor.state,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 9.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// 攻撃を受けたときの衝撃。アイコンの上で、光がはじけて、輪と火花が広がって消える。
class _ImpactBurst extends StatelessWidget {
  const _ImpactBurst({super.key, required this.color, this.slash = false});

  /// アイコンの外へはみ出す幅（上下左右）。攻撃を受けたと一目で分かるよう、大きめに広げる。
  static const double overhang = 34;

  /// 演出の長さ。
  static const duration = Duration(milliseconds: 800);

  final Color color;

  /// 〈物理〉の斬撃の線を描くか。
  final bool slash;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: duration,
        builder: (context, t, _) => CustomPaint(
          size: const Size.square(_Portrait._size + overhang * 2),
          painter: _ImpactPainter(t: t, color: color, slash: slash),
        ),
      ),
    );
  }
}

class _ImpactPainter extends CustomPainter {
  const _ImpactPainter({
    required this.t,
    required this.color,
    this.slash = false,
  });

  /// 演出の進み具合（0〜1）。1 で何も描かない。
  final double t;
  final Color color;
  final bool slash;

  @override
  void paint(Canvas canvas, Size size) {
    if (t >= 1) return;
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2;
    final grow = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0).toDouble();

    // 肖像そのものを、受けた攻撃の色で光らせる（点滅して消える）。
    final tint = (1 - t / 0.5).clamp(0.0, 1.0).toDouble();
    if (tint > 0) {
      final blink = 0.6 + 0.4 * math.cos(t * math.pi * 8).abs();
      canvas.drawCircle(
        center,
        _Portrait._size / 2 + 2,
        Paint()..color = color.withValues(alpha: 0.6 * tint * blink),
      );
    }

    // はじける光（はじめに強く、すぐ消える）。
    final flash = (1 - t / 0.45).clamp(0.0, 1.0).toDouble();
    if (flash > 0) {
      canvas.drawCircle(
        center,
        radius * (0.35 + 0.45 * grow),
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  Colors.white.withValues(alpha: 0.95 * flash),
                  color.withValues(alpha: 0.75 * flash),
                  color.withValues(alpha: 0),
                ],
                stops: const [0, 0.55, 1],
              ).createShader(
                Rect.fromCircle(
                  center: center,
                  radius: radius * (0.35 + 0.45 * grow),
                ),
              ),
      );
    }

    // 広がる輪。
    canvas.drawCircle(
      center,
      radius * (0.3 + 0.7 * grow),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6 * fade + 1
        ..color = color.withValues(alpha: 0.95 * fade),
    );

    // 外へ飛ぶ火花（8本。長さを交互に変える）。
    final spark = Paint()
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: fade);
    for (var i = 0; i < 8; i++) {
      final angle = math.pi / 8 + i * math.pi / 4;
      final direction = Offset(math.cos(angle), math.sin(angle));
      final reach = i.isEven ? 1.0 : 0.78;
      final from = radius * (0.25 + 0.5 * grow) * reach;
      final to = radius * (0.45 + 0.55 * grow) * reach;
      spark.strokeWidth = (i.isEven ? 5 : 3.5) * fade + 1;
      canvas.drawLine(
        center + direction * from,
        center + direction * to,
        spark,
      );
    }

    // 〈物理〉は、肖像を横切る斬撃の線を2本（すばやく伸びて、細くなって消える）。
    if (slash) {
      final reach = _Portrait._size * 0.75;
      for (final (i, angle) in [(-math.pi / 4) * 3, -math.pi / 6].indexed) {
        final start = i * 0.08;
        final p = ((t - start) / 0.22).clamp(0.0, 1.0).toDouble();
        if (p <= 0) continue;
        final life = (1 - (t - start) / 0.7).clamp(0.0, 1.0).toDouble();
        if (life <= 0) continue;
        final direction = Offset(math.cos(angle), math.sin(angle));
        final from = center - direction * reach;
        final to = from + direction * (reach * 2 * Curves.easeOut.transform(p));
        canvas.drawLine(
          from,
          to,
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 7 * life + 1
            ..color = color.withValues(alpha: 0.85 * life),
        );
        canvas.drawLine(
          from,
          to,
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 2.5 * life + 0.5
            ..color = Colors.white.withValues(alpha: life),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_ImpactPainter old) =>
      old.t != t || old.color != color || old.slash != slash;
}

/// 丸い肖像。行動できる人は金色に光り、味方には小さなハートを付ける。
/// 味方の肖像は Discord のアイコン。プレイヤーは、無い・読めないときは決まった絵。それも読めなければ頭文字の丸。
class _Portrait extends StatelessWidget {
  const _Portrait({
    required this.actor,
    required this.enemy,
    required this.active,
  });

  final BattleActor actor;
  final bool enemy;
  final bool active;

  static const double _size = 52;

  @override
  Widget build(BuildContext context) {
    final glow = active ? _gold : (enemy ? _plumDeep : AppColors.raspberry);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: _size,
          height: _size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: enemy
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_plum, _plumDeep],
                  )
                : AppColors.gradient,
            border: Border.all(
              color: active ? _gold : Colors.white,
              width: active ? 3 : 2,
            ),
            boxShadow: [
              BoxShadow(
                color: glow.withValues(alpha: active ? 0.7 : 0.25),
                blurRadius: active ? 16 : 8,
                spreadRadius: active ? 2 : 0,
              ),
            ],
          ),
          child: ClipOval(child: BattleActorFace(actor: actor)),
        ),
        if (actor.mine)
          Positioned(
            right: -4,
            top: -4,
            child: CircleAvatar(
              radius: 9,
              backgroundColor: Colors.white,
              child: Icon(Icons.favorite, size: 11, color: AppColors.raspberry),
            ),
          ),
      ],
    );
  }
}

/// キャラクターの上に出す出来事（「《ヒール》成功」「接近」など）。出来事の見え方で色を変える。
/// 今出ている出来事のうち、発動ロールを持つ最新のもの（サイコロを転がす）。無ければ null。
BattleCallout? _rolling(List<BattleCallout> pills) {
  for (final c in pills.reversed) {
    if (c.roll != null) return c;
  }
  return null;
}

class _CalloutPill extends StatelessWidget {
  const _CalloutPill({super.key, required this.text, required this.tone});

  final String text;
  final BattleTone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (tone) {
      BattleTone.success => (_heal, Colors.white),
      BattleTone.failure => (_damage, Colors.white),
      BattleTone.alert => (_gold, AppColors.ink),
      BattleTone.neutral => (Colors.white, AppColors.raspberry),
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.6, end: 1),
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutBack,
      builder: (context, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0).toDouble(),
        child: Transform.scale(scale: t, child: child),
      ),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 128),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(10),
          boxShadow: [
            BoxShadow(
              color: AppColors.raspberry.withValues(alpha: 0.12),
              blurRadius: 4,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: foreground,
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}

/// 資源のゲージを2列に並べる。並びは HP・SAN ／ SP・MP（Bot の返す順には頼らない）。
/// 1つだけのとき（エネミーの HP）は左に寄せる。
class _Gauges extends StatelessWidget {
  const _Gauges({required this.resources, required this.enemy});

  final List<BattleResource> resources;
  final bool enemy;

  @override
  Widget build(BuildContext context) {
    final items = BattleResource.ordered(resources);
    if (items.isEmpty) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Row(
              children: [
                Expanded(child: _gauge(items[i])),
                const SizedBox(width: 6),
                Expanded(
                  child: i + 1 < items.length
                      ? _gauge(items[i + 1])
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _gauge(BattleResource resource) =>
      _Gauge(
        resource: resource,
        color: colorOf(resource.name, enemy),
        trail: trailOf(resource.name, enemy),
        enemy: enemy,
      );

  /// 減った分の影の色：ゲージと同じ色を淡くしたもの（濃い色や濁った色にせず、ふわりと残って消えるように見せる）。
  static Color trailOf(String name, bool enemy) => switch (name) {
    'HP' => enemy ? const Color(0xFFF2B0E9) : const Color(0xFFFFA9C3),
    'SP' => const Color(0xFFFFCDAA),
    'SAN' => const Color(0xFFA3C8EC),
    'MP' => const Color(0xFFD5BAF0),
    _ => AppColors.raspberryLight,
  };

  static Color colorOf(String name, bool enemy) => switch (name) {
    'HP' => enemy ? _hpEnemy : _hpAlly,
    'SP' => _amber,
    'SAN' => _sky,
    'MP' => _lavender,
    _ => AppColors.inkSoft,
  };

}

/// 資源1つのゲージ。「名前 現在/最大」を、バーの中に入れる（画面を取らないように）。
/// 文字は白い縁取りの濃い色にして、バーの色の上でも空の部分でも読めるようにする。
/// 減ったときは、減った分を鮮やかな濃い色で残してから、あとを追って縮める。
/// 増えたときは、増える分を明るい色で先に伸ばしてから、あとを追って満たす。
class _Gauge extends StatefulWidget {
  const _Gauge({
    required this.resource,
    required this.color,
    required this.trail,
    required this.enemy,
  });

  final BattleResource resource;
  final Color color;

  /// 減った分に残す影の色。
  final Color trail;
  final bool enemy;

  static const double height = 12;

  @override
  State<_Gauge> createState() => _GaugeState();
}

class _GaugeState extends State<_Gauge> {
  /// 直前の変化が、増えた（回復した）ものか。
  bool _gained = false;

  /// 何体目か。同じ名前の次のエネミーが出てきたら進める（前の戦闘で倒れた空のゲージを引き継がない）。
  int _life = 0;

  /// 満ちている割合。最大値がまだ分からないときは、残っていれば満タンとして出す。
  static double _ratioOf(BattleResource r) => r.max <= 0
      ? (r.value > 0 ? 1.0 : 0.0)
      : (r.value / r.max).clamp(0.0, 1.0).toDouble();

  @override
  void didUpdateWidget(_Gauge old) {
    super.didUpdateWidget(old);
    final before = _ratioOf(old.resource), now = _ratioOf(widget.resource);
    if (before != now) _gained = now > before;
    if (widget.enemy && before <= 0 && now >= 1) {
      _life++;
      _gained = false;
    }
  }

  /// 先に動く棒と、あとを追う棒の動き方。
  static const _lead = Duration(milliseconds: 260);
  static const _follow = Duration(milliseconds: 1500);
  static const _followCurve = Interval(.45, 1, curve: Curves.easeInOutCubic);

  // 白い影を四方に重ねて縁取りにする（文字を二重に置かない）。
  static TextStyle get _style => TextStyle(
    fontSize: 9,
    height: 1.0,
    fontWeight: FontWeight.bold,
    color: AppColors.ink,
    shadows: [
      Shadow(color: Colors.white, offset: Offset(1, 0), blurRadius: 1),
      Shadow(color: Colors.white, offset: Offset(-1, 0), blurRadius: 1),
      Shadow(color: Colors.white, offset: Offset(0, 1), blurRadius: 1),
      Shadow(color: Colors.white, offset: Offset(0, -1), blurRadius: 1),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final resource = widget.resource;
    final color = widget.color;
    final ratio = _ratioOf(resource);
    String label(double value) =>
        '${resource.name} ${formatNumber(value)}/${formatNumber(resource.max)}';
    return ClipRRect(
      borderRadius: BorderRadius.circular(_Gauge.height / 2),
      child: SizedBox(
        height: _Gauge.height,
        child: Stack(
          key: ValueKey(_life),
          fit: StackFit.expand,
          children: [
            // 空の部分は白に近くして、満ちている色とはっきり分ける
            ColoredBox(color: Color.lerp(Colors.white, AppColors.blush, .45)!),
            // 後ろの棒は、減った分の影（淡い色）か、これから満ちる分（明るい色）
            _bar(
              ratio,
              _gained
                  ? const Color(0xFFFFE27A)
                  : widget.trail,
              _gained ? _lead : _follow,
              _gained ? Curves.easeOutCubic : _followCurve,
            ),
            _bar(
              ratio,
              color,
              _gained ? _follow : _lead,
              _gained ? _followCurve : Curves.easeOutCubic,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: resource.value),
                  duration: const Duration(milliseconds: 450),
                  builder: (_, value, _) => Text(
                    label(
                      value == resource.value ? value : value.roundToDouble(),
                    ),
                    maxLines: 1,
                    style: _style,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ゲージの棒。長さが変わると、[duration] をかけて伸び縮みする。
Widget _bar(double ratio, Color color, Duration duration, Curve curve) =>
    TweenAnimationBuilder<double>(
      tween: Tween(end: ratio),
      duration: duration,
      curve: curve,
      child: ColoredBox(color: color),
      builder: (_, width, child) => FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: width.clamp(0.0, 1.0),
        child: child,
      ),
    );

/// ACT の札。アイコンの下端に重ねて出す。0 のときは薄くする（もう行動できない）。
class _ActBadge extends StatelessWidget {
  const _ActBadge({required this.act});

  final double act;

  /// アイコンの下へはみ出す高さ。
  static const double overhang = 6;

  @override
  Widget build(BuildContext context) {
    final empty = act <= 0;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
      decoration: BoxDecoration(
        color: empty ? Colors.white : _gold,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: empty ? AppColors.blush : _amber, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppColors.raspberry.withValues(alpha: 0.14),
            blurRadius: 3,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Text(
        'ACT ${formatNumber(act)}',
        maxLines: 1,
        style: TextStyle(
          color: empty ? AppColors.inkSoft : AppColors.ink,
          fontSize: 10,
          height: 1.2,
          fontWeight: FontWeight.w900,
        ),
      ),
    );
  }
}

/// 数字が跳ねてから上へ浮かんで消える演出。白い縁取りで、どの背景でも読めるようにする。
class _FloatText extends StatelessWidget {
  const _FloatText({
    super.key,
    required this.text,
    required this.color,
    this.size = 26,
  });

  final String text;
  final Color color;

  /// 文字の大きさ（ダメージの数字は大きく、状態の名前は小さく）。
  final double size;

  /// 演出の長さ（戦場の側で、この後に数字を消す）。
  static const duration = Duration(milliseconds: 1800);

  static const _style = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w900,
    height: 1.0,
  );

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      builder: (context, t, child) {
        // 最初の4分の1で跳ねるように大きくし、そのあと上へ浮かぶ。後の4割で消える。
        final pop = t < 0.25 ? Curves.easeOutBack.transform(t / 0.25) : 1.0;
        final scale = 0.5 + 0.5 * pop;
        final fade = t < 0.6 ? 1.0 : ((1 - t) / 0.4).clamp(0.0, 1.0).toDouble();
        final rise = Curves.easeOut.transform(t);
        return Opacity(
          opacity: fade,
          child: Transform.translate(
            // ダイスに重ならないところまで浮かべる
            offset: Offset(0, -22 * rise),
            child: Transform.scale(scale: scale, child: child),
          ),
        );
      },
      child: Stack(
        children: [
          // 白い縁取り（後ろに重ねる文字）。
          Text(
            text,
            style: _style.copyWith(
              fontSize: size,
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 5
                ..color = Colors.white,
            ),
          ),
          Text(text, style: _style.copyWith(
              fontSize: size,color: color)),
        ],
      ),
    );
  }
}

