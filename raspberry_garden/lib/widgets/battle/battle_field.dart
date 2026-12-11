import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../info_card.dart';
import 'battle_events.dart';
import 'battle_floats.dart';
import 'battle_unit.dart';

/// 戦場。上がエネミー、下が味方。行動できるキャラクターは金色に光り、今の番の人は「▶」で示す。
/// スキルの発動と成否・接近はキャラクターの上に出し、遭遇・進行・ドロップは戦場の上の知らせにする。
class BattleField extends StatelessWidget {
  const BattleField({
    super.key,
    required this.status,
    required this.floats,
    this.callouts = const [],
    this.notes = const [],
  });

  final BattleStatus status;
  final List<BattleFloat> floats;

  /// キャラクターの上に出す出来事（スキルの発動と成否・接近）。
  final List<BattleCallout> callouts;

  /// 戦場の上に出す出来事（遭遇・進行・ドロップ）。新しいものを1つ出す。
  final List<BattleCallout> notes;

  @override
  Widget build(BuildContext context) {
    if (!status.started) {
      return const Center(
        child: InfoCard(text: '参加者を集めています。\nチャットで「?add party」と入力してください。'),
      );
    }

    final enemies = status.actors.where((a) => !a.isAlly).toList();
    final allies = status.actors.where((a) => a.isAlly).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        const padding = 8.0;
        final inner = constraints.maxWidth - padding * 2;
        // 3体が並ぶ幅を目安に1体の幅を決める（狭い画面では小さく、広い画面では大きく）。
        final unit = ((inner - 16) / 3).clamp(88.0, 116.0).toDouble();
        return Container(
          padding: const EdgeInsets.all(padding),
          decoration: glassCard(radius: 24, opacity: 0.45),
          child: Stack(
            children: [
              // 高さが足りないときは縮めて、全員と知らせを見せる（上や下を切らない）。
              Positioned.fill(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: SizedBox(
                    width: inner,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 34),
                        if (notes.isNotEmpty) _NoteBanner(note: notes.last),
                        _row(enemies, unit),
                        Container(
                          height: 1,
                          margin: const EdgeInsets.symmetric(
                            horizontal: 24,
                            vertical: 6,
                          ),
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                        _row(allies, unit),
                      ],
                    ),
                  ),
                ),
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
      },
    );
  }

  Widget _row(List<BattleActor> actors, double unit) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 12,
      children: [
        for (final actor in actors)
          BattleUnit(
            actor: actor,
            width: unit,
            active: status.actionable.contains(actor.name),
            acting:
                status.turnHolder.isNotEmpty && status.turnHolder == actor.id,
            floats: floats.where((f) => f.actorId == actor.id).toList(),
            callouts: callouts.where((c) => c.actorId == actor.id).toList(),
          ),
      ],
    );
  }
}

/// 「ターン N」と、今どちらの番か（結果のときは「結果」）。進行ロールの進みも並べる。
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
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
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
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
          if (status.progress.isNotEmpty) ...[
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                status.progress,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.raspberry,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 戦場の上の知らせ（遭遇・進行ロール・ドロップ）。出来事の見え方で色を変え、ふわっと出す。
class _NoteBanner extends StatelessWidget {
  const _NoteBanner({required this.note});

  final BattleCallout note;

  @override
  Widget build(BuildContext context) {
    final color = switch (note.tone) {
      BattleTone.alert => const Color(0xFFFFE3A3),
      BattleTone.success => const Color(0xFFD5F1E6),
      BattleTone.failure => const Color(0xFFF8D7DE),
      BattleTone.neutral => Colors.white,
    };
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: TweenAnimationBuilder<double>(
        key: ValueKey(note.id),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 300),
        builder: (context, t, child) => Opacity(opacity: t, child: child),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.95),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.blush, width: 1),
          ),
          child: Text(
            note.text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.ink,
              fontSize: 12,
              fontWeight: FontWeight.bold,
              height: 1.3,
            ),
          ),
        ),
      ),
    );
  }
}
