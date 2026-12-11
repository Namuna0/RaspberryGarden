import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';

/// 戦闘の上の帯。戦場の上に、ずっと見えるように出す。
/// 1段目：今のフェーズ・ターン・どちらの番か・進行。
/// 2段目：直近の知らせ（フェーズの移行・行動順が回ってきた）。次の知らせが来るまで出し続ける。
/// 3段目：今の番の人、または今行動できる人。
/// 帯は内容で高さが変わるが、戦場は残りの高さを使う（戦場の中の並びは動かさない）。
class BattlePhaseBar extends StatelessWidget {
  const BattlePhaseBar({super.key, required this.status});

  final BattleStatus status;

  @override
  Widget build(BuildContext context) {
    final notice = status.latestNotice;
    final who = _whoLine();
    final side = _sideLabel();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: glassCard(radius: 18, opacity: 0.94),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Flexible(
                child: _Chip(
                  status.phaseName.isEmpty ? '戦闘中' : status.phaseName,
                  filled: true,
                ),
              ),
              if (status.turn > 0) ...[
                const SizedBox(width: 6),
                _Chip('ターン ${status.turn}'),
              ],
              if (side.isNotEmpty) ...[const SizedBox(width: 6), _Chip(side)],
              if (status.progress.isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    status.progress,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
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
          if (notice != null) ...[
            const SizedBox(height: 6),
            _Notice(notice: notice),
          ],
          if (who.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              who,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 今どちらの番か。結果の段階と、エンカウントフェーズ（まだターンが始まっていない）では出さない。
  String _sideLabel() {
    if (status.resultPhase || status.inEncounter || status.activeTeam.isEmpty)
      return '';
    return '${status.activeTeam}の番';
  }

  /// 今の番の人（決まっていれば）。無ければ今行動できる人。結果の段階では出さない。
  String _whoLine() {
    if (status.resultPhase) return '';
    if (status.turnHolder.isNotEmpty) {
      for (final actor in status.actors) {
        if (actor.id == status.turnHolder) return '今の番：${actor.name}';
      }
    }
    if (status.actionable.isNotEmpty) {
      return '行動できる人：${status.actionable.join('、')}';
    }
    return '';
  }
}

/// 帯の中の印（フェーズ・ターン・番）。
class _Chip extends StatelessWidget {
  const _Chip(this.label, {this.filled = false});

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? AppColors.raspberry : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: filled ? null : Border.all(color: AppColors.blush, width: 1.5),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: filled ? Colors.white : AppColors.ink,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// 直近の知らせ。新しいものが来たときだけふわっと出す（同じ知らせは出し直さない）。
class _Notice extends StatelessWidget {
  const _Notice({required this.notice});

  final BattleEvent notice;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      key: ValueKey(notice.seq),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 300),
      builder: (context, t, child) => Opacity(opacity: t, child: child),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.blush.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.campaign_rounded,
              size: 16,
              color: AppColors.raspberry,
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                notice.text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
