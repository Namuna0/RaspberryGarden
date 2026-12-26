import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../garden_popup.dart';
import 'battle_dice.dart';

/// 重症ロールの結果の窓。戦場の上に重ね、閉じるまで消えない（重症は戦闘の後も残るため、見落とさせない）。
/// 画面を切り替える窓（showDialog）にすると、演出の前に操作の窓を閉じる処理と重なって閉じてしまうので、
/// 戦場の部品として出す。
class BattleInjuryCard extends StatelessWidget {
  const BattleInjuryCard({
    super.key,
    required this.injuries,
    required this.onClose,
  });

  /// 出す結果（kind が injury の出来事）。同時に何人か振ったときは、並べて出す。
  final List<BattleEvent> injuries;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // 後ろの戦場は、押しても反応しない（角は戦場の枠に合わせる）
    decoration: BoxDecoration(
      color: AppColors.ink.withValues(alpha: 0.28),
      borderRadius: BorderRadius.circular(24),
    ),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Center(
        child: GardenPopup(
          margin: const EdgeInsets.all(16),
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '重症ロール',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.raspberry,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Flexible(
                child: SingleChildScrollView(
                  child: Column(
                    children: [
                      for (final e in injuries)
                        _InjuryResult(key: ValueKey(e.seq), injury: e),
                    ],
                  ),
                ),
              ),
              if (injuries.any((e) => e.skill.isNotEmpty))
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    '付いた重症は、キャラクターを長押しすると、いつでも確かめられます。',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 11.5),
                  ),
                ),
              TextButton(
                onPressed: onClose,
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.raspberry,
                ),
                child: const Text('閉じる'),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 1人分の結果。サイコロが止まってから、付いた重症とその効果を出す。
class _InjuryResult extends StatelessWidget {
  const _InjuryResult({super.key, required this.injury});

  final BattleEvent injury;

  @override
  Widget build(BuildContext context) {
    final state = injury.skill;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          Text(
            injury.actor,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.ink,
              fontSize: 14,
              fontWeight: FontWeight.bold,
            ),
          ),
          if (injury.roll case final face?)
            Padding(
              padding: const EdgeInsets.only(top: 12, bottom: 6),
              child: Transform.scale(
                scale: 1.6,
                child: BattleRollDice(
                  value: face,
                  ok: injury.ok,
                  seed: injury.seq,
                  sides: 6,
                ),
              ),
            ),
          const SizedBox(height: 6),
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: BattleRollDice.duration,
            // 場所は先に空けておき、サイコロが止まってから見せる
            builder: (context, t, child) => Opacity(
              opacity: injury.roll == null || t >= BattleRollDice.settle
                  ? 1
                  : 0,
              child: child,
            ),
            child: Column(
              children: [
                if (state.isNotEmpty)
                  Text(
                    '《$state》',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.danger,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  injury.text,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
