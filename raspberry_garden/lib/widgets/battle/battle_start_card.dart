import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';

/// 戦闘が無いときの入口。エリア名を入れると、参加者を集める画面になる（?enc エリア名）。
class BattleStartCard extends StatefulWidget {
  const BattleStartCard({
    super.key,
    required this.onStart,
    this.lastRun,
    this.notice,
  });

  /// 入力したエリア名で探索を始める。
  final ValueChanged<String> onStart;

  /// 前回の探索の結果（遭遇なしで完了したとき）。無ければ null。
  final String? lastRun;

  /// Bot の最新の案内（うまくいかなかった理由など）。無ければ null。
  final String? notice;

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
    final notice = widget.notice;
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
              decoration: glassCard(opacity: 0.92),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '⚔ 戦闘を始める',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.raspberry,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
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
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 12.5,
                        height: 1.5,
                      ),
                    ),
                  ],
                  if (notice != null && notice.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    _NoticeBox(text: notice),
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
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 14,
                      ),
                      decoration: const InputDecoration(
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

/// Bot の最新の案内を、長いときはスクロールして見せる。
class _NoticeBox extends StatelessWidget {
  const _NoticeBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.blush, width: 1.5),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Botからの案内',
            style: TextStyle(
              color: AppColors.raspberry,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 96),
            child: SingleChildScrollView(
              child: Text(
                text,
                style: const TextStyle(
                  color: AppColors.ink,
                  fontSize: 12.5,
                  height: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 戦闘は作ったが、まだ始まっていないときの画面（エリア・エネミー・参加者）。
class BattleWaitingCard extends StatelessWidget {
  const BattleWaitingCard({super.key, required this.status});

  final BattleStatus status;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 420),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
        decoration: glassCard(opacity: 0.92),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              // エリアが決まる前（探索の途中）は、参加者を集める段階ではない。
              status.area.isEmpty ? '探索を進めています' : '参加者を集めています',
              textAlign: TextAlign.center,
              style: const TextStyle(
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
              _WaitingLine(label: '進行', value: status.progress),
            _WaitingLine(
              label: 'エネミー',
              value: status.enemies.isEmpty ? '（未定）' : status.enemies.join('、'),
            ),
            _WaitingLine(
              label: '参加者',
              value: status.party.isEmpty ? 'まだいません' : status.party.join('、'),
            ),
            const SizedBox(height: 12),
            Text(
              status.area.isEmpty
                  ? '案内にしたがって、探索を進めてください。'
                  : '「参加」でパーティーに加わります。\nそろったら進行役が「戦闘開始」を押してください。',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppColors.inkSoft,
                fontSize: 12.5,
                height: 1.6,
              ),
            ),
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
              style: const TextStyle(
                color: AppColors.raspberry,
                fontWeight: FontWeight.bold,
              ),
            ),
            TextSpan(text: value),
          ],
        ),
        style: const TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
      ),
    );
  }
}
