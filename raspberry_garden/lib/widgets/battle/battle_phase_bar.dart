import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import 'battle_cut_in.dart';

/// 戦闘の上の帯。戦場の上に、ずっと見えるように出す。
/// 1段目：今のフェーズ・ターン・どちらの番か・進行。
/// 2段目：直近の知らせ（フェーズの移行・行動順が回ってきた）。次の知らせが来るまで出し続ける。
/// 3段目：処理中の印、または今の番の人・今行動できる人。3段目は常に同じ高さの行を取る（出し入れで帯の高さは変わらない）。
/// 処理中の印はここに出すので、操作の窓（ポップアップ）の中の高さは処理のたびに変わらない。
class BattlePhaseBar extends StatelessWidget {
  const BattlePhaseBar({
    super.key,
    required this.status,
    this.busy = false,
    this.playing,
  });

  /// 開始アニメを順に見せているあいだは、いま見せているところ（帯だけが先に進まないように）。
  final BattleCutIn? playing;

  final BattleStatus status;

  /// 操作を送って、Bot の返事を待っているあいだ。3段目に「処理中です」と出す。
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final playing = this.playing;
    final gathering = status.gathering && playing == null;
    BattleEvent line(String text) => BattleEvent(
      seq: 0,
      kind: 'phase',
      actorId: '',
      actor: '',
      skill: '',
      ok: null,
      text: text,
    );
    final notice = gathering
        ? line(_gatherLine())
        : playing == null
        ? status.latestNotice
        : line(
            // 行動順は、数字が決まる前に先行のチームを見せない
            playing.kind == BattleCutInKind.actor
                ? '${playing.title}${playing.subtitle}'
                : [
                    playing.title,
                    if (playing.kind != BattleCutInKind.initiative)
                      playing.subtitle,
                  ].where((s) => s.isNotEmpty).join('：'),
          );
    final who = gathering
        ? '参加者：${status.party.isEmpty ? 'まだいません' : status.party.join('、')}'
        : playing == null
        ? _whoLine()
        : playing.kind == BattleCutInKind.actor
        ? '今の番：${playing.title}'
        : '';
    final side = playing == null
        ? _sideLabel()
        : playing.kind == BattleCutInKind.turn ||
              playing.kind == BattleCutInKind.actor
        ? '${playing.team}の番'
        : '';
    final turn = playing?.turn ?? status.turn;
    final phase = gathering
        ? '参加者を集めています'
        : playing?.phaseName ?? status.phaseName;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: descriptionCard(radius: 18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              // 残りの幅はフェーズの名前に使う（名前が「メインフェ…」と切れないように）
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: _Chip(
                        phase.isEmpty ? '戦闘中' : phase,
                        filled: true,
                      ),
                    ),
                    if (turn > 0) ...[
                      const SizedBox(width: 6),
                      _Chip('ターン $turn'),
                    ],
                    if (side.isNotEmpty) ...[
                      const SizedBox(width: 6),
                      _Chip(side),
                    ],
                  ],
                ),
              ),
              // 進行を1回ずつ見せているあいだは、何回目で止まるかを先に出さない
              if (status.progress.isNotEmpty &&
                  playing?.kind != BattleCutInKind.progress) ...[
                const SizedBox(width: 8),
                Text(
                  status.progress,
                  maxLines: 1,
                  style: TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          // 知らせが無いときも、1行分の高さを残す（出たときに、下の戦場を押し下げない）
          Visibility(
            visible: notice != null,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: _Notice(notice: notice ?? line('　')),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 18,
            child: Align(
              alignment: Alignment.centerLeft,
              child: busy ? const _Busy() : _whoText(who),
            ),
          ),
        ],
      ),
    );
  }

  /// 3段目の文字（今の番・行動できる人）。無いときは何も出さない（行は残す）。
  Widget _whoText(String who) {
    if (who.isEmpty) return const SizedBox.shrink();
    return Text(
      who,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: AppColors.ink,
        fontSize: 12.5,
        fontWeight: FontWeight.bold,
      ),
    );
  }

  /// 参加者を集めているあいだの案内（その人が押せるボタンのことだけを書く）。
  String _gatherLine() => status.canJoin
      ? '「参加」でパーティーに加わります。'
      : status.isHost
      ? 'そろったら「戦闘開始」を押してください。'
      : '進行役が「戦闘開始」を押すと始まります。';

  /// 今どちらの番か。結果の段階と、エンカウントフェーズ（まだターンが始まっていない）では出さない。
  String _sideLabel() {
    if (status.resultPhase || status.inEncounter || status.activeTeam.isEmpty) {
      return '';
    }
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
        // ふちの太さはそろえる（印の数が変わっても、帯の高さを変えない）
        border: Border.all(
          color: filled ? AppColors.raspberry : AppColors.blush,
          width: 1.5,
        ),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: filled ? AppColors.onAccent : AppColors.ink,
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
            Icon(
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
                style: TextStyle(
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

/// 処理中の印（操作を送って、Bot の返事を待っているあいだ）。
class _Busy extends StatelessWidget {
  const _Busy();

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: 12,
          height: 12,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: AppColors.raspberry,
          ),
        ),
        SizedBox(width: 8),
        Flexible(
          child: Text(
            '処理中です…（終わるまで操作はできません）',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 12.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}
