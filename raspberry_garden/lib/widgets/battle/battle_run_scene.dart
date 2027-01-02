import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../models/pending_gain.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';
import 'battle_cut_in.dart';
import 'battle_field.dart';
import 'battle_result_card.dart';

/// 遭遇せずに終わった進行ロールを、戦場の中で1回ずつ見せてから、結果（起きたこと・記録した内容）を出す。
class BattleRunScene extends StatefulWidget {
  const BattleRunScene({
    super.key,
    required this.run,
    required this.onClose,
    this.pending = const [],
    this.filed = const [],
    this.fileLater = false,
    this.onFile,
    this.closeLabel = '閉じる',
    this.lead = 450,
  });

  final BattleRun run;
  final String closeLabel;

  /// 初めの1回を出すまでの間（ミリ秒）。
  final int lead;

  /// 結果を閉じる。null のときは押せない（処理中など）。
  final VoidCallback? onClose;

  /// 記録待ちの入手と、今この画面で記録した内容（BattleResultCard と同じ）。
  final List<PendingGain> pending;
  final List<String> filed;
  final bool fileLater;
  final VoidCallback? onFile;

  @override
  State<BattleRunScene> createState() => _BattleRunSceneState();
}

class _BattleRunSceneState extends State<BattleRunScene>
    with SingleTickerProviderStateMixin {
  late final BattleCutIn _walk = BattleCutIn.progress(
    widget.run.steps,
    total: widget.run.rolls.length,
    lead: widget.lead,
  );

  late final AnimationController _clock =
      AnimationController(vsync: this, duration: _walk.duration)
        ..addStatusListener((s) {
          if (s.isCompleted) setState(() {});
        })
        // 残りの進行ロールが無かったときは、すぐに結果を出す
        ..forward(from: widget.run.steps.isEmpty ? 1 : 0);

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BattleStage(
    area: widget.run.area,
    child: _clock.isCompleted
        ? BattleStageCard(child: _card())
        : Positioned.fill(child: BattleCutInLayer(cutIn: _walk)),
  );

  Widget _card() {
    final run = widget.run;
    final asks = widget.pending.isNotEmpty && !widget.fileLater;
    return BattlePinnedColumn(
      buttons: [
        asks
            ? BattlePillButton(
                label: '入手を記録する（記録先を選ぶ）',
                style: 'primary',
                onTap: widget.onFile,
              )
            : BattlePillButton(
                label: widget.closeLabel,
                style: 'primary',
                onTap: widget.onClose,
              ),
      ],
      children: [
        BattleStageTitle(run.closing.isEmpty ? '進行ロールの結果' : run.closing),
        const SizedBox(height: 8),
        Text(
          // 戦闘のあとの続きでは、残りの進行ロールだけのことを書く
          run.steps.isEmpty
              ? '進行ロールをすべて終えました。'
              : run.from == 0
              ? 'エネミーとは遭遇しませんでした。'
              : '残りの進行では、エネミーと遭遇しませんでした。',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.ink,
            fontSize: 13.5,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 12),
        for (final r in run.steps) ...[
          Text(
            '${r.step}回目　1d100(${r.die})　${r.empty ? '何もなかった' : r.text}',
            style: TextStyle(
              color: r.empty ? AppColors.inkSoft : AppColors.ink,
              fontSize: 12.5,
              height: 1.6,
              fontWeight: r.empty ? FontWeight.w500 : FontWeight.bold,
            ),
          ),
          for (final note in r.notes)
            Padding(
              padding: const EdgeInsets.only(left: 14),
              child: Text(
                note,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 12,
                  height: 1.5,
                ),
              ),
            ),
        ],
        if (widget.pending.isNotEmpty)
          BattlePendingGains(pending: widget.pending),
        if (run.records.isNotEmpty || widget.filed.isNotEmpty)
          BattleRecordBox(records: [...run.records, ...widget.filed]),
      ],
    );
  }
}

/// 戦闘を終えたあとの記録（全滅ロールの結果・続けられなかった理由など）を、窓ではなく戦場の中に出す。
class BattleReportScene extends StatelessWidget {
  const BattleReportScene({
    super.key,
    required this.area,
    required this.title,
    required this.text,
    required this.onClose,
    this.label = '閉じる',
  });

  final String area;
  final String title;
  final String text;
  final VoidCallback? onClose;
  final String label;

  @override
  Widget build(BuildContext context) => BattleStage(
    area: area,
    child: BattleStageCard(
      child: BattlePinnedColumn(
        buttons: [
          BattlePillButton(label: label, style: 'primary', onTap: onClose),
        ],
        children: [
          BattleStageTitle(title),
          const SizedBox(height: 12),
          Text(
            text,
            style: TextStyle(color: AppColors.ink, fontSize: 13, height: 1.6),
          ),
        ],
      ),
    ),
  );
}

/// 戦場のまん中に、ふわりと現れる囲み。
class BattleStageCard extends StatelessWidget {
  const BattleStageCard({super.key, required this.child, this.framed = true});

  final Widget child;

  /// 囲みを付けるか（付けないときは、中身が自分の囲みを持っている）。
  final bool framed;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0, end: 1),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOutCubic,
          builder: (_, t, child) => Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, 16 * (1 - t)),
              child: child,
            ),
          ),
          child: framed
              ? Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
                  decoration: descriptionCard(radius: 24),
                  child: child,
                )
              : child,
        ),
      ),
    ),
  );
}

/// 戦場の囲みの、飾りの文字の見出し。
class BattleStageTitle extends StatelessWidget {
  const BattleStageTitle(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontFamily: 'KaiseiDecol',
      fontFamilyFallback: const [AppTheme.fontFamily],
      color: AppColors.raspberry,
      fontSize: 22,
      fontWeight: FontWeight.w700,
    ),
  );
}
