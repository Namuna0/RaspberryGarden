import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// 達成値・ダメージの数字。小数点以下は無いので切り捨てる。
String wholeNumber(double v) => v.floor().toString();

/// 数字が決まるまでの、転がっている途中の数字。止まる前は、目まぐるしく変わる。
/// t は 0〜1 の進み、settle はそこで止まる進み、seed は数字の並びを変える値、top は出す数字の上限。
double rollingValue(
  double t,
  double settle,
  double value,
  int seed,
  double top,
) {
  if (t >= settle) return value;
  final frame = (t * 24).floor();
  final upper = top < 1 ? 1 : top.ceil();
  return ((frame * 7919 + seed * 104729) % upper + 1).toDouble();
}

/// 発動ロールの演出。サイコロが転がり、数字が決まる。決まった数字は、成功なら緑、失敗なら赤。
class BattleRollDice extends StatelessWidget {
  const BattleRollDice({
    super.key,
    required this.value,
    this.target,
    this.ok,
    this.seed = 0,
    this.animate = true,
    this.sides = 100,
    this.die,
  });

  /// 行動順ロールのダイス目。あれば、この目で止まってから、達成値を「72 → 3636」のように続けて出す。
  final int? die;

  final double value;
  final double? target;
  final bool? ok;
  final int seed;

  /// false なら転がさずに、決まった数字だけを出す（前の行動の達成値を残しておくとき）。
  final bool animate;

  /// サイコロの面の数（転がっている間に出す数字の上限）。
  final int sides;

  /// 転がっている長さ。この後に数字が決まる。
  static const rolling = Duration(milliseconds: 700);
  static const duration = Duration(milliseconds: 1000);

  /// 数字が決まるときの、演出の進み（0〜1）。
  static final settle = rolling.inMilliseconds / duration.inMilliseconds;

  @override
  Widget build(BuildContext context) {
    final die = this.die;
    final face = die?.toDouble() ?? value;
    final top = face > sides ? face : sides.toDouble();
    final decided = switch (ok) {
      true => const Color(0xFF2E9C73),
      false => const Color(0xFFC8254F),
      null => AppColors.ink,
    };
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: animate ? 0 : 1, end: 1),
      duration: duration,
      builder: (context, t, _) {
        final done = t >= settle;
        final shown = rollingValue(t, settle, face, seed, top);
        // 転がっている間は、サイコロを回す
        final turn = done ? 0.0 : t * 6;
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: done ? decided : AppColors.inkSoft,
              width: 1.2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.12),
                blurRadius: 4,
                offset: const Offset(0, 1),
              ),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Transform.rotate(
                angle: turn * 3.14159,
                child: Icon(
                  Icons.casino_rounded,
                  size: 13,
                  color: done ? decided : AppColors.inkSoft,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                // 「49 目標値30」のように出す。目標値は、転がっている間も出しておく
                die != null && done
                    ? '$die → ${wholeNumber(value)}'
                    : target == null
                    ? wholeNumber(shown)
                    : '${wholeNumber(shown)} 目標値${wholeNumber(target!)}',
                style: TextStyle(
                  color: done ? decided : AppColors.ink,
                  fontSize: done ? 12 : 11,
                  fontWeight: FontWeight.w900,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// ダメージの数字の演出。数字が転がってから決まり、上へ浮かんで消える。
class BattleRollingDamage extends StatelessWidget {
  const BattleRollingDamage({
    super.key,
    required this.amount,
    required this.color,
    this.seed = 0,
  });

  final double amount;
  final Color color;
  final int seed;

  static const duration = Duration(milliseconds: 1800);

  /// 転がっている長さの割合（最初の3割）。
  static const settle = 0.3;

  static const _style = TextStyle(
    fontSize: 26,
    fontWeight: FontWeight.w900,
    height: 1.0,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  @override
  Widget build(BuildContext context) {
    final top = amount < 10 ? 10.0 : amount * 1.6;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      builder: (context, t, _) {
        final done = t >= settle;
        final text =
            '-${wholeNumber(rollingValue(t, settle, amount, seed, top))}';
        // 決まった瞬間に跳ね、そのあと上へ浮かぶ。後の4割で消える。
        final after = done ? (t - settle) / (1 - settle) : 0.0;
        final pop = done && after < 0.2
            ? Curves.easeOutBack.transform(after / 0.2)
            : 1.0;
        final scale = done ? 0.8 + 0.2 * pop : 0.8;
        final fade = t < 0.6 ? 1.0 : ((1 - t) / 0.4).clamp(0.0, 1.0).toDouble();
        final rise = Curves.easeOut.transform(after);
        return Opacity(
          opacity: fade,
          child: Transform.translate(
            // ダイスに重ならないところまで浮かべる
            offset: Offset(0, -22 * rise),
            child: Transform.scale(
              scale: scale,
              child: Stack(
                children: [
                  Text(
                    text,
                    style: _style.copyWith(
                      foreground: Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 5
                        ..color = Colors.white,
                    ),
                  ),
                  Text(
                    text,
                    style: _style.copyWith(
                      color: done ? color : color.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
