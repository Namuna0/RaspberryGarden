import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import 'battle_events.dart';
import 'battle_dice.dart';
import 'battle_floats.dart';

// 戦場の色。エネミーは紫、味方は苺色、行動できる人は金色、ダメージは赤、回復は緑。
// 資源は HP 苺・SP 琥珀・SAN 空色・MP 藤色で分ける。
const _plum = Color(0xFFE5A1D3);
const _plumDeep = Color(0xFFC477B6);
const _lavender = Color(0xFFB58DD6);
const _amber = Color(0xFFF3AA82);
const _sky = Color(0xFF5E9BD1);
const _gold = Color(0xFFFFE5C5);
const _damage = Color(0xFFC8254F);
const _heal = Color(0xFF2E9C73);
// 攻撃を受けたときの衝撃。〈物理〉は赤、〈魔法〉は青。
const _impactPhysical = Color(0xFFE5303A);
const _impactMagic = Color(0xFF2F7BEA);

/// 戦場の1体（丸い肖像・名前・資源のゲージ）。エネミーは紫、味方は苺色。
/// 味方は Discord のアイコンを出し、アイコンが無いときは頭文字の丸にする。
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

  /// 長押ししたとき（ステータスの窓を開く）。
  final VoidCallback? onLongPress;

  final BattleActor actor;

  /// 1体の幅。画面の幅に合わせて戦場が決める。
  final double width;

  /// 今行動できるか（金色に光る）。
  final bool active;

  /// 今の番の人か（名前に「▶」を付けて示す）。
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
    final defeated = hp != null && hp.value <= 0;
    final gauges = actor.resources.where((r) => r.name != 'ACT').toList();
    // ダメージ（回復ではない数字）があったとき、肖像を揺らす。最新の数字で揺れ直す。
    final hits = [
      ...floats.where((f) => !f.heal).map((f) => f.id),
      ...callouts.where((c) => c.amount != null).map((c) => -c.id),
    ];
    final portrait = _Portrait(actor: actor, enemy: enemy, active: active);
    // 文字で出す出来事と、衝撃で出す出来事（攻撃を受けた）に分ける。
    final pills = callouts.where((c) => c.impact == null).toList();
    final impacts = callouts.where((c) => c.impact != null).toList();
    // 〈回避〉〈防御〉を成功させた演出（新しいものを1つ）。
    final reactions = pills.where((c) => c.reaction != null).toList();
    final reaction = reactions.isEmpty ? null : reactions.last;
    // サイコロを転がす行動は、止まって成功が分かってから動く。
    final reactionDelay = reaction?.roll == null
        ? Duration.zero
        : BattleReactionMotion.afterRoll;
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
              height: 88,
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
                          child: hits.isNotEmpty
                              ? _Shake(
                                  key: ValueKey(hits.last),
                                  child: portrait,
                                )
                              : reaction == null
                              ? portrait
                              : BattleReactionMotion(
                                  key: ValueKey('react${reaction.id}'),
                                  reaction: reaction.reaction!,
                                  delay: reactionDelay,
                                  // かわす向き：戦場の中央から離れる側へ
                                  away: enemy ? -1 : 1,
                                  child: portrait,
                                ),
                        ),
                        if (reaction != null)
                          Positioned(
                            left: -_ImpactBurst.overhang,
                            top: -_ImpactBurst.overhang,
                            right: -_ImpactBurst.overhang,
                            bottom: -_ImpactBurst.overhang,
                            child: BattleReactionEffect(
                              key: ValueKey('reactFx${reaction.id}'),
                              reaction: reaction.reaction!,
                              delay: reactionDelay,
                              away: enemy ? -1 : 1,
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
                              color: impacts.last.impact == BattleImpact.magic
                                  ? _impactMagic
                                  : _impactPhysical,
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
                  for (final f in floats)
                    Positioned(
                      key: ValueKey('floatAt${f.id}'),
                      top: 18,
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
                  // 攻撃で受けたダメージは、数字が転がってから決まる。
                  // ダメージの数字は、スキル名やサイコロより手前（一番上）に重ねる。
                  for (final c in impacts.where((c) => c.amount != null))
                    Positioned(
                      // 前の数字が消えても、作り直して転がり直さないよう、外側に鍵を付ける
                      key: ValueKey('damageAt${c.id}'),
                      top: 18,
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
              child: Text(
                acting ? '▶ ${actor.name}' : actor.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 3),
            _Gauges(resources: gauges, enemy: enemy),
            const SizedBox(height: 2),
            Text(
              actor.state,
              style: const TextStyle(color: AppColors.inkSoft, fontSize: 9.5),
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
/// 味方の肖像は Discord のアイコン。読めないときや無いときは頭文字の丸。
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
    final initial = Center(
      child: Text(
        initialOf(actor.name),
        style: const TextStyle(
          color: AppColors.onAccent,
          fontSize: 21,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    final iconUrl = enemy ? null : actor.iconUrl;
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
          child: iconUrl == null
              ? initial
              : ClipOval(
                  child: Image.network(
                    iconUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => initial,
                  ),
                ),
        ),
        if (actor.mine)
          const Positioned(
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

  /// 資源の並びの決まり。ここに無い名前は、後ろにもとの順で出す。
  static const _rank = ['HP', 'SAN', 'SP', 'MP'];

  @override
  Widget build(BuildContext context) {
    final items = _ordered(resources);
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
      _Gauge(resource: resource, color: _gaugeColor(resource.name, enemy));

  static Color _gaugeColor(String name, bool enemy) => switch (name) {
    'HP' => enemy ? _plum : AppColors.raspberry,
    'SP' => _amber,
    'SAN' => _sky,
    'MP' => _lavender,
    _ => AppColors.inkSoft,
  };

  /// 決まった並びに直す。同じ順位の資源は、もとの順を保つ。
  static List<BattleResource> _ordered(List<BattleResource> resources) {
    int rankOf(int index) {
      final at = _rank.indexOf(resources[index].name);
      return at < 0 ? _rank.length : at;
    }

    final order = [for (var i = 0; i < resources.length; i++) i];
    order.sort((a, b) {
      final byRank = rankOf(a).compareTo(rankOf(b));
      return byRank != 0 ? byRank : a.compareTo(b);
    });
    return [for (final i in order) resources[i]];
  }
}

/// 資源1つのゲージ。「名前 現在/最大」を、バーの中に入れる（画面を取らないように）。
/// 文字は白い縁取りの濃い色にして、バーの色の上でも空の部分でも読めるようにする。
class _Gauge extends StatelessWidget {
  const _Gauge({required this.resource, required this.color});

  final BattleResource resource;
  final Color color;

  static const double height = 12;

  // 白い影を四方に重ねて縁取りにする（文字を二重に置かない）。
  static const _style = TextStyle(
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
    final ratio = resource.max <= 0
        ? 0.0
        : (resource.value / resource.max).clamp(0.0, 1.0).toDouble();
    final label =
        '${resource.name} ${formatNumber(resource.value)}/${formatNumber(resource.max)}';
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: AppColors.blush.withValues(alpha: 0.9)),
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: ratio,
              child: ColoredBox(color: color.withValues(alpha: 0.85)),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 5),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(label, maxLines: 1, style: _style),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
  const _FloatText({super.key, required this.text, required this.color});

  final String text;
  final Color color;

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
            offset: Offset(0, -40 * rise),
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
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 5
                ..color = Colors.white,
            ),
          ),
          Text(text, style: _style.copyWith(color: color)),
        ],
      ),
    );
  }
}

/// 演出の進み具合（0〜1）。delay の間は 0 のまま待つ。
double _afterDelay(double t, Duration delay, Duration length) {
  final total = (delay + length).inMilliseconds;
  final start = delay.inMilliseconds / total;
  return ((t - start) / (1 - start)).clamp(0.0, 1.0).toDouble();
}

/// 〈回避〉〈防御〉を成功させたときの、肖像の動き。
/// 回避：横へひらりと跳んでかわし、元の位置へ戻る。防御：ぐっと身構えて受け止め、押し返す。
class BattleReactionMotion extends StatelessWidget {
  const BattleReactionMotion({
    super.key,
    required this.reaction,
    required this.child,
    this.delay = Duration.zero,
    this.away = 1,
  });

  /// サイコロが止まるまでの待ち（発動ロールのある行動）。
  static const afterRoll = Duration(milliseconds: 750);

  /// 動きの長さ。
  static const length = Duration(milliseconds: 800);

  final BattleReaction reaction;
  final Widget child;
  final Duration delay;

  /// 戦場の中央から離れる向き（下の列は 1、上の列は -1）。
  final double away;

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: delay + length,
      child: child,
      builder: (context, value, inner) {
        final t = _afterDelay(value, delay, length);
        if (t <= 0 || t >= 1) return inner!;
        if (reaction == BattleReaction.dodge) {
          // すばやく横へ跳び（少し浮いて傾く）、ゆっくり戻る
          final out = t < .3
              ? Curves.easeOutCubic.transform(t / .3)
              : 1 - Curves.easeInOutCubic.transform((t - .3) / .7);
          final hop = math.sin(math.pi * (t / .6).clamp(0.0, 1.0));
          return Transform.translate(
            offset: Offset(30 * out, -away * 7 * hop),
            child: Transform.rotate(angle: .22 * out, child: inner),
          );
        }
        // 身構えて縮み（中央の側から押される）、押し返して少し大きくなってから戻る
        final brace = t < .25
            ? Curves.easeOut.transform(t / .25)
            : 1 - Curves.easeOutBack.transform((t - .25) / .75);
        final jolt = math.sin(t * math.pi * 6) * 2.5 * (1 - t);
        return Transform.translate(
          offset: Offset(jolt, away * 5 * brace),
          child: Transform.scale(scale: 1 - .1 * brace, child: inner),
        );
      },
    );
  }
}

/// 〈回避〉〈防御〉を成功させたときの、肖像の上の光。
/// 回避：元の位置に残る残像と、横へ流れる風の線。防御：盾の光と、はじかれる火花。
class BattleReactionEffect extends StatelessWidget {
  const BattleReactionEffect({
    super.key,
    required this.reaction,
    this.delay = Duration.zero,
    this.away = 1,
  });

  final BattleReaction reaction;
  final Duration delay;
  final double away;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: delay + BattleReactionMotion.length,
        builder: (context, value, _) => CustomPaint(
          size: const Size.square(_Portrait._size + _ImpactBurst.overhang * 2),
          painter: _ReactionPainter(
            t: _afterDelay(value, delay, BattleReactionMotion.length),
            reaction: reaction,
            away: away,
          ),
        ),
      ),
    );
  }
}

class _ReactionPainter extends CustomPainter {
  const _ReactionPainter({
    required this.t,
    required this.reaction,
    required this.away,
  });

  final double t;
  final BattleReaction reaction;
  final double away;

  static const _wind = Color(0xFF5EC8E8);
  static const _shield = Color(0xFFF2B63C);

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0 || t >= 1) return;
    final center = size.center(Offset.zero);
    const r = _Portrait._size / 2;
    final fade = (1 - t).clamp(0.0, 1.0).toDouble();
    if (reaction == BattleReaction.dodge) {
      // 元の位置に残る残像（薄い輪が2つ、遅れて消える）
      for (final (i, lag) in const [0.0, .12].indexed) {
        final life = (1 - (t - lag) / .55).clamp(0.0, 1.0).toDouble();
        if (t < lag || life <= 0) continue;
        canvas.drawCircle(
          center + Offset(9.0 * i, 0),
          r,
          Paint()..color = Colors.white.withValues(alpha: .38 * life),
        );
        canvas.drawCircle(
          center + Offset(9.0 * i, 0),
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = _wind.withValues(alpha: .8 * life),
        );
      }
      // 横へ流れる風の線
      final line = Paint()
        ..strokeCap = StrokeCap.round
        ..color = _wind.withValues(alpha: .9 * fade);
      final sweep = Curves.easeOutCubic.transform((t / .5).clamp(0.0, 1.0));
      for (final (i, dy) in const [-16.0, -4.0, 9.0, 19.0].indexed) {
        final length = (i.isEven ? 30.0 : 20.0) * (1 - t * .5);
        final x = center.dx - r - 6 + (r * 2 + 18) * sweep - i * 5;
        line.strokeWidth = (i.isEven ? 3 : 2) * fade + .5;
        canvas.drawLine(
          Offset(x - length, center.dy + dy),
          Offset(x, center.dy + dy),
          line,
        );
      }
      return;
    }

    // 盾：攻撃の来る側（戦場の中央の側）に出て、強く光ってから消える
    final pop = Curves.easeOutBack.transform((t / .3).clamp(0.0, 1.0));
    final shieldCenter = center + Offset(0, -away * 4);
    final flash = (1 - t / .4).clamp(0.0, 1.0).toDouble();
    canvas.drawCircle(
      center,
      r + 5 + 4 * pop,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4 * fade + 1
        ..color = _shield.withValues(alpha: .95 * fade),
    );
    if (flash > 0) {
      canvas.drawCircle(
        center,
        r + 2,
        Paint()..color = Colors.white.withValues(alpha: .5 * flash),
      );
    }
    final w = 30.0 * pop, h = 36.0 * pop;
    if (w > 1) {
      final path = Path()
        ..moveTo(shieldCenter.dx, shieldCenter.dy - h / 2)
        ..quadraticBezierTo(
          shieldCenter.dx + w * .35,
          shieldCenter.dy - h * .38,
          shieldCenter.dx + w / 2,
          shieldCenter.dy - h * .36,
        )
        ..quadraticBezierTo(
          shieldCenter.dx + w * .52,
          shieldCenter.dy + h * .2,
          shieldCenter.dx,
          shieldCenter.dy + h / 2,
        )
        ..quadraticBezierTo(
          shieldCenter.dx - w * .52,
          shieldCenter.dy + h * .2,
          shieldCenter.dx - w / 2,
          shieldCenter.dy - h * .36,
        )
        ..quadraticBezierTo(
          shieldCenter.dx - w * .35,
          shieldCenter.dy - h * .38,
          shieldCenter.dx,
          shieldCenter.dy - h / 2,
        )
        ..close();
      canvas.drawPath(
        path,
        Paint()..color = _shield.withValues(alpha: .78 * fade),
      );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5
          ..strokeJoin = StrokeJoin.round
          ..color = Colors.white.withValues(alpha: fade),
      );
    }
    // はじかれる火花（中央の側へ散る）
    final spark = Paint()
      ..strokeCap = StrokeCap.round
      ..color = Colors.white.withValues(alpha: fade);
    final grow = Curves.easeOutCubic.transform(t);
    for (var i = 0; i < 5; i++) {
      final angle = -away * math.pi / 2 + (i - 2) * .42;
      final direction = Offset(math.cos(angle), math.sin(angle));
      spark.strokeWidth = (i.isEven ? 3.5 : 2.5) * fade + .5;
      canvas.drawLine(
        center + direction * (r + 4 + 16 * grow),
        center + direction * (r + 10 + 26 * grow),
        spark,
      );
    }
  }

  @override
  bool shouldRepaint(_ReactionPainter old) =>
      old.t != t || old.reaction != reaction || old.away != away;
}

/// ダメージを受けたときに、肖像を左右に短く揺らす。
class _Shake extends StatelessWidget {
  const _Shake({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 600),
      builder: (context, t, inner) => Transform.translate(
        // 攻撃を受けたと分かるよう、大きく揺らす（少し縦にも揺れる）
        offset: Offset(
          math.sin(t * math.pi * 7) * 11 * (1 - t),
          math.cos(t * math.pi * 9) * 3 * (1 - t),
        ),
        child: inner,
      ),
      child: child,
    );
  }
}
