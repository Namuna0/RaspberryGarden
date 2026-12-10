import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../info_card.dart';
import 'battle_floats.dart';
import 'battle_unit.dart';

/// 戦場。上がエネミー、下が味方。行動できるキャラクターは金色に光る。
class BattleField extends StatelessWidget {
  const BattleField({super.key, required this.status, required this.floats});

  final BattleStatus status;
  final List<BattleFloat> floats;

  @override
  Widget build(BuildContext context) {
    if (!status.started) {
      return const Center(
        child: InfoCard(text: '参加者を集めています。\nチャットで「?add party」と入力してください。'),
      );
    }

    final enemies = status.actors.where((a) => !a.isAlly).toList();
    final allies = status.actors.where((a) => a.isAlly).toList();

    return Container(
      padding: const EdgeInsets.fromLTRB(8, 8, 8, 12),
      decoration: glassCard(radius: 24, opacity: 0.45),
      child: Stack(
        children: [
          Column(
            children: [
              const SizedBox(height: 34),
              Expanded(child: Center(child: SingleChildScrollView(child: _row(enemies)))),
              Container(
                height: 1,
                margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
                color: Colors.white.withValues(alpha: 0.9),
              ),
              Expanded(child: Center(child: SingleChildScrollView(child: _row(allies)))),
            ],
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: Center(child: _TurnChip(status: status)),
          ),
        ],
      ),
    );
  }

  Widget _row(List<BattleActor> actors) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 12,
      children: [
        for (final actor in actors)
          BattleUnit(
            actor: actor,
            active: status.actionable.contains(actor.name),
            floats: floats.where((f) => f.actorId == actor.id).toList(),
          ),
      ],
    );
  }
}

/// 「ターン N」と、今どちらの番か（結果のときは「結果」）。
class _TurnChip extends StatelessWidget {
  const _TurnChip({required this.status});

  final BattleStatus status;

  @override
  Widget build(BuildContext context) {
    final side = status.resultPhase
        ? '結果'
        : status.activeTeam.isEmpty
            ? ''
            : '${status.activeTeam}の番';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.blush, width: 1.5),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'ターン ${status.turn}',
            style: const TextStyle(color: AppColors.ink, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          if (side.isNotEmpty) ...[
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.raspberry,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                side,
                style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
