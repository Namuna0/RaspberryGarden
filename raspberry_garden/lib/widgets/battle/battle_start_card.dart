import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../navigation/app_section.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';
import 'battle_cut_in.dart';

/// 戦闘が無いときの入口。エリア名を入れると、参加者を集める画面になる（?enc エリア名）。
class BattleStartCard extends StatefulWidget {
  const BattleStartCard({
    super.key,
    required this.onStart,
    this.lastRun,
    this.onClose,
  });

  /// 入力したエリア名で探索を始める。
  final ValueChanged<String> onStart;

  /// 終わった探索の結果を閉じる（?battle close）。結果があるときだけ出す。
  final VoidCallback? onClose;

  /// 前回の探索の結果（遭遇なしで完了したとき）。無ければ null。
  final String? lastRun;

  @override
  State<BattleStartCard> createState() => _BattleStartCardState();
}

class _BattleStartCardState extends State<BattleStartCard> {
  final _areaCtrl = TextEditingController();

  @override
  void dispose() {
    _areaCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final area = _areaCtrl.text.trim();
    if (area.isEmpty) return;
    _areaCtrl.clear();
    widget.onStart(area);
  }

  @override
  Widget build(BuildContext context) {
    final lastRun = widget.lastRun;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              decoration: descriptionCard(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        AppSection.battle.icon,
                        size: 18,
                        color: AppColors.raspberry,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '戦闘を始める',
                        style: TextStyle(
                          color: AppColors.raspberry,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'エリア名を入れて「探索を始める」を押すと、\n参加者を集める画面になります。\n（先にログインしたキャラクターで参加します）',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 12.5,
                      height: 1.6,
                    ),
                  ),
                  if (lastRun != null && lastRun.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      '前回の探索：$lastRun\n探索は終わりました。次のエリアを入れられます。',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                    if (widget.onClose case final close?) ...[
                      const SizedBox(height: 8),
                      BattlePillButton(
                        label: '探索の結果を閉じる',
                        style: 'secondary',
                        onTap: close,
                      ),
                    ],
                  ],
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.blush, width: 1.5),
                    ),
                    child: TextField(
                      controller: _areaCtrl,
                      textInputAction: TextInputAction.go,
                      onSubmitted: (_) => _submit(),
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: '例：アルゼーペン近郊',
                        hintStyle: TextStyle(color: AppColors.inkSoft),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  BattlePillButton(
                    label: '探索を始める',
                    style: 'primary',
                    onTap: _submit,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 戦闘のあいだ（前の戦闘が終わり、次の遭遇の前）の画面。続きの進行は冒険の画面で行う。
class BattleBetweenCard extends StatelessWidget {
  const BattleBetweenCard({
    super.key,
    required this.status,
    this.onOpenAdventure,
  });

  final BattleStatus status;

  /// 冒険の画面を開く。
  final VoidCallback? onOpenAdventure;

  @override
  Widget build(BuildContext context) => Center(
    child: Container(
      constraints: const BoxConstraints(maxWidth: 420),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: descriptionCard(),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            [
              '探索を進めています',
              if (status.progress.isNotEmpty) status.progress,
            ].join('\n'),
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            '戦闘は終わりました。\n冒険の画面で、探索の続き（進行）を進めてください。',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 12.5,
              height: 1.6,
            ),
          ),
          if (onOpenAdventure != null) ...[
            const SizedBox(height: 12),
            BattlePillButton(
              label: '冒険の画面へ',
              style: 'primary',
              onTap: onOpenAdventure,
            ),
          ],
        ],
      ),
    ),
  );
}

/// 参加者を集めているあいだ、戦場の上に出す進行ロールの一覧。
class BattleGatherBoard extends StatelessWidget {
  const BattleGatherBoard({super.key, required this.rolls});

  final List<BattleProgressRoll> rolls;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 420),
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
    decoration: descriptionCard(radius: 16),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 8, bottom: 2),
          child: Text(
            '進行ロール',
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        BattleRollBoard(rolls: rolls),
      ],
    ),
  );
}

/// 参加者を集めているあいだ、下の欄に「操作」の代わりに出すボタン（押せるものだけ）。
/// どちらも押せない人には、待っていることを伝える。高さは「操作」と同じ。
class BattleGatherButtons extends StatelessWidget {
  const BattleGatherButtons({
    super.key,
    this.onJoin,
    this.onStart,
    this.busy = false,
  });

  final VoidCallback? onJoin;
  final VoidCallback? onStart;

  /// 送った操作の返事を待っているあいだ。
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final buttons = [
      if (!busy && onJoin != null)
        BattlePillButton(label: '参加', style: 'primary', onTap: onJoin),
      if (!busy && onStart != null)
        BattlePillButton(label: '戦闘開始', style: 'primary', onTap: onStart),
    ];
    if (buttons.isEmpty) {
      return BattlePillButton(
        label: busy ? '処理中…' : '開始を待っています',
        style: 'secondary',
        onTap: null,
      );
    }
    return Row(
      children: [
        for (final (i, button) in buttons.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(child: button),
        ],
      ],
    );
  }
}
