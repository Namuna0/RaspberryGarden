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

/// 戦闘は作ったが、まだ始まっていないときの画面（エリア・エネミー・参加者）。
class BattleWaitingCard extends StatelessWidget {
  const BattleWaitingCard({
    super.key,
    required this.status,
    this.onOpenAdventure,
    this.onStart,
  });

  final BattleStatus status;

  /// 「戦闘開始」を押したとき。今は押せないとき（処理中・まだ参加していないなど）は null。
  final VoidCallback? onStart;

  /// 冒険の画面を開く（戦闘が終わって、探索の続きを進めるとき）。
  final VoidCallback? onOpenAdventure;

  /// 戦闘のあいだ（前の戦闘が終わり、次の遭遇の前）。続きの進行は冒険の画面で行う。
  bool get _betweenBattles => status.area.isEmpty;

  /// まだパーティーに入っておらず、「参加」を押せる人か。
  bool get _canJoin =>
      status.prompt?.buttons.any((b) => b.command == '?add party') ?? false;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: descriptionCard(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              // エリアが決まる前（探索の途中）は、参加者を集める段階ではない。
              _betweenBattles ? '探索を進めています' : '参加者を集めています',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.raspberry,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            _WaitingLine(
              label: 'エリア',
              value: status.area.isEmpty ? '（未定）' : status.area,
            ),
            if (status.progress.isNotEmpty)
              // 「進行：2/5」の「進行：」は見出しと重なるので外す
              _WaitingLine(label: '進行', value: status.progress.replaceFirst('進行：', '')),
            _WaitingLine(
              label: 'エネミー',
              value: status.enemies.isEmpty ? '（未定）' : status.enemies.join('、'),
            ),
            _WaitingLine(
              label: '参加者',
              value: status.party.isEmpty ? 'まだいません' : status.party.join('、'),
            ),
            if (status.rolls.length > 1) ...[
              const SizedBox(height: 4),
              const _WaitingLine(label: '進行ロール', value: ''),
              BattleRollBoard(rolls: status.rolls),
            ],
            const SizedBox(height: 12),
            Text(
              _betweenBattles
                  ? '戦闘は終わりました。\n冒険の画面で、探索の続き（進行）を進めてください。'
                  // 「参加」のボタンがある人にだけ、参加のしかたを案内する
                  : '${_canJoin ? '「参加」でパーティーに加わります。\n' : ''}'
                        '${status.isHost ? 'そろったら「戦闘開始」を押してください。' : '進行役が「戦闘開始」を押すと始まります。'}',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: 12.5,
                height: 1.6,
              ),
            ),
            if (!_betweenBattles && onStart != null) ...[
              const SizedBox(height: 12),
              BattlePillButton(
                label: '戦闘開始',
                style: 'primary',
                onTap: onStart,
              ),
            ],
            if (_betweenBattles && onOpenAdventure != null) ...[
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
}

class _WaitingLine extends StatelessWidget {
  const _WaitingLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label：',
              style: TextStyle(
                color: AppColors.raspberry,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextSpan(text: value),
          ],
        ),
        style: TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
      ),
    );
  }
}
