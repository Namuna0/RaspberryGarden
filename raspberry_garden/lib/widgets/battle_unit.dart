import 'package:flutter/material.dart';
import '../models/battle_status.dart';
import '../theme/app_theme.dart';

/// 戦場に出る数字（HP の増減）。前回の更新からの差を出す。
class BattleFloat {
  const BattleFloat({
    required this.id,
    required this.actorId,
    required this.text,
    required this.heal,
  });

  final int id;
  final String actorId;
  final String text;
  final bool heal;
}

/// 戦場の1体（丸い肖像・名前・HP/MP のゲージ）。エネミーは紫、味方は苺色。
class BattleUnit extends StatelessWidget {
  const BattleUnit({
    super.key,
    required this.actor,
    this.active = false,
    this.floats = const [],
  });

  final BattleActor actor;
  final bool active;
  final List<BattleFloat> floats;

  static const double width = 104;
  static const _plum = Color(0xFF8E4A6E);
  static const _plumDeep = Color(0xFF5B2A44);
  static const _lavender = Color(0xFFB58DD6);
  static const _gold = Color(0xFFFFD27A);
  static const _damage = Color(0xFFC8254F);
  static const _heal = Color(0xFF2E9C73);

  BattleResource? _resource(String name) {
    for (final r in actor.resources) {
      if (r.name == name) return r;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final enemy = actor.team != '味方';
    final hp = _resource('HP');
    final mp = _resource('MP') ?? _resource('SP');
    final defeated = hp != null && hp.value <= 0;
    final initial = actor.name.trim().isEmpty ? '?' : actor.name.trim().characters.first;

    return SizedBox(
      width: width,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 80,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Positioned(
                  bottom: 0,
                  child: Opacity(
                    opacity: defeated ? 0.4 : 1,
                    child: _portrait(enemy, initial),
                  ),
                ),
                for (final f in floats)
                  Positioned(
                    top: 0,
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
              ],
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: enemy ? _plum : AppColors.raspberry, width: 1),
            ),
            child: Text(
              actor.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.ink, fontSize: 11, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 4),
          if (hp != null) _Gauge(label: 'HP', resource: hp, color: enemy ? _plum : AppColors.raspberry),
          if (mp != null) _Gauge(label: mp.name, resource: mp, color: _lavender),
          const SizedBox(height: 2),
          Text(
            actor.state,
            style: const TextStyle(color: AppColors.inkSoft, fontSize: 9.5),
          ),
        ],
      ),
    );
  }

  Widget _portrait(bool enemy, String initial) {
    final glow = active ? _gold : (enemy ? _plumDeep : AppColors.raspberry);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: enemy
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [_plum, _plumDeep],
                  )
                : AppColors.gradient,
            border: Border.all(color: active ? _gold : Colors.white, width: active ? 3 : 2),
            boxShadow: [
              BoxShadow(
                color: glow.withValues(alpha: active ? 0.7 : 0.25),
                blurRadius: active ? 16 : 8,
                spreadRadius: active ? 2 : 0,
              ),
            ],
          ),
          child: Text(
            initial,
            style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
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

class _Gauge extends StatelessWidget {
  const _Gauge({required this.label, required this.resource, required this.color});

  final String label;
  final BattleResource resource;
  final Color color;

  static String _num(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final ratio = resource.max <= 0 ? 0.0 : (resource.value / resource.max).clamp(0.0, 1.0).toDouble();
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
              '${_num(resource.value)}/${_num(resource.max)}',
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
