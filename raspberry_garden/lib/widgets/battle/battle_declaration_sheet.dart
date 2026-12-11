import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import 'battle_controls.dart';

/// スキル宣言時の窓。スキルの詳細と処理予定を出し、宣言か取消かを選んでもらう。
/// 窓の外を押しても閉じない（2つのボタンのどちらかで答える）。
class BattleDeclarationSheet extends StatelessWidget {
  const BattleDeclarationSheet({
    super.key,
    required this.prompt,
    required this.onAnswer,
  });

  /// 宣言の案内（スキルの詳細と処理予定の文章、宣言と取消のボタン）。
  final BattlePrompt prompt;

  /// ボタンが押されたとき、そのコマンド（?y か ?n）を渡す。
  final ValueChanged<String> onAnswer;

  @override
  Widget build(BuildContext context) {
    final maxHeight = MediaQuery.sizeOf(context).height * 0.6;
    final buttons = <Widget>[];
    for (var i = 0; i < prompt.buttons.length; i++) {
      final button = prompt.buttons[i];
      if (i > 0) buttons.add(const SizedBox(width: 10));
      buttons.add(
        Expanded(
          child: BattlePillButton(
            label: button.label,
            style: button.style,
            onTap: () => onAnswer(button.command),
          ),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: AppColors.blush,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                'スキルを宣言します',
                style: TextStyle(
                  color: AppColors.raspberry,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxHeight),
                child: SingleChildScrollView(
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.blush.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      prompt.text,
                      style: const TextStyle(
                        color: AppColors.ink,
                        fontSize: 13,
                        height: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Row(children: buttons),
            ],
          ),
        ),
      ),
    );
  }
}
