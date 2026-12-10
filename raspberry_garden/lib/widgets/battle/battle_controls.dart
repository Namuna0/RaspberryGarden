import 'package:flutter/material.dart';

import '../../models/discord_message.dart';
import '../../theme/app_theme.dart';

/// 最新の案内（Bot の返事など）を1枚の窓に出す。長いときはスクロールし、「ログ」で記録を開く。
class BattleMessageWindow extends StatelessWidget {
  const BattleMessageWindow({super.key, required this.notice, required this.onLog});

  final DiscordMessage? notice;
  final VoidCallback onLog;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
      decoration: glassCard(radius: 16, opacity: 0.94),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  notice?.user ?? '案内',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.raspberry, fontSize: 12, fontWeight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                onPressed: onLog,
                icon: const Icon(Icons.receipt_long_rounded, size: 16),
                label: const Text('ログ'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.raspberry,
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 72),
            child: SingleChildScrollView(
              child: Text(
                notice?.content ?? '（まだ案内はありません）',
                style: const TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 行動のコマンド（宣言・決定・取消・行動終了・状況）。
class BattleCommandWindow extends StatelessWidget {
  const BattleCommandWindow({super.key, required this.onSend});

  final Future<void> Function(String command) onSend;

  static const _commands = [
    ('宣言', '?dec'),
    ('決定', '?y'),
    ('取消', '?n'),
    ('行動終了', '?end'),
    ('状況', '?battle status'),
  ];

  static const _primaryCommand = '?y';

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: glassCard(radius: 16, opacity: 0.94),
      child: Row(
        children: [
          for (final (label, command) in _commands)
            Expanded(
              child: _CommandButton(
                label: label,
                primary: command == _primaryCommand,
                onTap: () => onSend(command),
              ),
            ),
        ],
      ),
    );
  }
}

class _CommandButton extends StatelessWidget {
  const _CommandButton({required this.label, required this.primary, required this.onTap});

  final String label;
  final bool primary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 38,
          decoration: BoxDecoration(
            gradient: primary ? AppColors.gradient : null,
            color: primary ? null : Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: primary ? null : Border.all(color: AppColors.blush, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  label,
                  style: TextStyle(
                    color: primary ? Colors.white : AppColors.raspberry,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 対象・スキルの番号を1〜10で選ぶ（?s 番号）。
class BattleNumberPad extends StatelessWidget {
  const BattleNumberPad({super.key, required this.onSend});

  final Future<void> Function(String command) onSend;

  static const _count = 10;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var n = 1; n <= _count; n++)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Material(
                color: Colors.transparent,
                child: Ink(
                  height: 30,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.blush, width: 1.5),
                  ),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => onSend('?s $n'),
                    child: Center(
                      child: Text(
                        '$n',
                        style: const TextStyle(
                          color: AppColors.raspberry,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
