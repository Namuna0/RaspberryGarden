import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import 'battle_events.dart';
import 'battle_floats.dart';

// 戦場の色。エネミーは紫、味方は苺色、行動できる人は金色、ダメージは赤、回復は緑。
const _plum = Color(0xFF8E4A6E);
const _plumDeep = Color(0xFF5B2A44);
const _lavender = Color(0xFFB58DD6);
const _gold = Color(0xFFFFD27A);
const _damage = Color(0xFFC8254F);
const _heal = Color(0xFF2E9C73);

/// 戦場の1体（丸い肖像・名前・HP/MP のゲージ）。エネミーは紫、味方は苺色。
/// 味方は Discord のアイコンを出し、アイコンが無いときは頭文字の丸にする。
class BattleUnit extends StatelessWidget {
  const BattleUnit({
    super.key,
    required this.actor,
    this.active = false,
    this.acting = false,
    this.floats = const [],
    this.callouts = const [],
  });

  final BattleActor actor;

  /// 今行動できるか（金色に光る）。
  final bool active;

  /// 今の番の人か（名前に「▶」を付けて示す）。
  final bool acting;

  /// この人に出ている数字（HP の増減）。
  final List<BattleFloat> floats;

  /// この人の上に出ている出来事（スキルの発動と成否・接近）。新しいものを1つ出す。
  final List<BattleCallout> callouts;

  static const double width = 104;

  @override
  Widget build(BuildContext context) {
    final enemy = !actor.isAlly;
    final hp = actor.resource('HP');
    final mp = actor.resource('MP') ?? actor.resource('SP');
    final defeated = hp != null && hp.value <= 0;

    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 96,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Positioned(
                  bottom: 0,
                  child: Opacity(
                    opacity: defeated ? 0.4 : 1,
                    child: _Portrait(
                      actor: actor,
                      enemy: enemy,
                      active: active,
                    ),
                  ),
                ),
                for (final f in floats)
                  Positioned(
                    top: 20,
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
                if (callouts.isNotEmpty)
                  Positioned(
                    top: 0,
                    left: -12,
                    right: -12,
                    child: Center(
                      child: _CalloutPill(
                        key: ValueKey(callouts.last.id),
                        text: callouts.last.text,
                        tone: callouts.last.tone,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 4),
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
          const SizedBox(height: 4),
          if (hp != null)
            _Gauge(
              label: 'HP',
              resource: hp,
              color: enemy ? _plum : AppColors.raspberry,
            ),
          if (mp != null)
            _Gauge(label: mp.name, resource: mp, color: _lavender),
          const SizedBox(height: 2),
          Text(
            actor.state,
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 9.5),
          ),
        ],
      ),
    );
  }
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

  @override
  Widget build(BuildContext context) {
    final glow = active ? _gold : (enemy ? _plumDeep : AppColors.raspberry);
    final initial = Center(
      child: Text(
        initialOf(actor.name),
        style: const TextStyle(
          color: Colors.white,
          fontSize: 22,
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
          width: 56,
          height: 56,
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
              color: Colors.black.withValues(alpha: 0.12),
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

/// 資源のゲージ（ラベル・バー・「現在/最大」）。
class _Gauge extends StatelessWidget {
  const _Gauge({
    required this.label,
    required this.resource,
    required this.color,
  });

  final String label;
  final BattleResource resource;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = resource.max <= 0
        ? 0.0
        : (resource.value / resource.max).clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Row(
        children: [
          SizedBox(
            width: 26,
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: const TextStyle(color: AppColors.inkSoft, fontSize: 9),
            ),
          ),
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: ratio,
                minHeight: 6,
                backgroundColor: AppColors.blush,
                valueColor: AlwaysStoppedAnimation(color),
              ),
            ),
          ),
          SizedBox(
            width: 40,
            child: Text(
              '${formatNumber(resource.value)}/${formatNumber(resource.max)}',
              maxLines: 1,
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.ink, fontSize: 9),
            ),
          ),
        ],
      ),
    );
  }
}

/// 数字が上へ浮かんで消える演出。
class _FloatText extends StatelessWidget {
  const _FloatText({super.key, required this.text, required this.color});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: (1 - t).clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, -30 * t), child: child),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 20,
          fontWeight: FontWeight.bold,
          shadows: const [Shadow(color: Colors.white, blurRadius: 4)],
        ),
      ),
    );
  }
}
