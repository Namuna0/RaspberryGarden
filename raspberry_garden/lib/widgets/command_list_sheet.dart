import 'package:flutter/material.dart';

import '../models/command_catalog.dart';
import '../theme/app_theme.dart';
import 'battle/battle_controls.dart';

/// チャットの入力欄の横に置く「コマンド」のボタン。押すと一覧を開く。
class CommandListButton extends StatelessWidget {
  const CommandListButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(28),
        onTap: onTap,
        child: Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: glassCard(radius: 28, opacity: 0.95),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.apps_rounded, size: 18, color: AppColors.raspberry),
              SizedBox(width: 6),
              Text(
                'コマンド',
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// コマンドの一覧の窓。押すと、そのまま送る、値を選んで送る、または入力欄に頭を入れて続きを打つ。
class CommandListSheet extends StatefulWidget {
  const CommandListSheet({
    super.key,
    required this.categories,
    required this.onSend,
    required this.onFill,
  });

  final List<CommandCategory> categories;

  /// 送るコマンドを決めたとき（窓は閉じてから呼ばれる）。
  final ValueChanged<String> onSend;

  /// 入力欄に入れる頭（例：「?enc 」）。
  final ValueChanged<String> onFill;

  @override
  State<CommandListSheet> createState() => _CommandListSheetState();
}

class _CommandListSheetState extends State<CommandListSheet> {
  /// 値を選ぶ項目のうち、今開いているもの（コマンドの頭）。
  String? _open;

  void _tap(CommandEntry entry) {
    if (entry.choices.isNotEmpty) {
      setState(() => _open = _open == entry.command ? null : entry.command);
    } else if (entry.needsText) {
      widget.onFill('${entry.command} ');
    } else {
      widget.onSend(entry.command);
    }
  }

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.sizeOf(context).height * 0.7;
    return Container(
      height: height,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      decoration: glassCard(radius: 24, opacity: 0.97),
      child: Column(
        children: [
          const Row(
            children: [
              Icon(Icons.apps_rounded, color: AppColors.raspberry, size: 18),
              SizedBox(width: 6),
              Text(
                'コマンド一覧',
                style: TextStyle(
                  color: AppColors.ink,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const Divider(color: AppColors.blush),
          Expanded(
            child: ListView(
              children: [
                for (final category in widget.categories) ...[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                    child: Text(
                      category.title,
                      style: const TextStyle(
                        color: AppColors.raspberry,
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  for (final entry in category.entries) _entry(entry),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _entry(CommandEntry entry) {
    final open = _open == entry.command;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: () => _tap(entry),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.label,
                        style: const TextStyle(
                          color: AppColors.ink,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        entry.description,
                        style: const TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  _hintIcon(entry, open),
                  color: AppColors.raspberry,
                  size: 18,
                ),
              ],
            ),
          ),
        ),
        if (open)
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final choice in entry.choices)
                  BattlePillButton(
                    label: choice,
                    style: 'secondary',
                    onTap: () => widget.onSend('${entry.command} $choice'),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  /// 押したときに何が起きるかの目印。
  static IconData _hintIcon(CommandEntry entry, bool open) {
    if (entry.choices.isNotEmpty) {
      return open ? Icons.expand_less_rounded : Icons.expand_more_rounded;
    }
    if (entry.needsText) return Icons.edit_rounded;
    return Icons.send_rounded;
  }
}
