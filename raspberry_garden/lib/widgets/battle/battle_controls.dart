import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';

/// 案内の窓。Bot が今求めている入力の文章を出す。長いときはスクロールする。
class BattleMessageWindow extends StatelessWidget {
  const BattleMessageWindow({super.key, required this.title, required this.text});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 8),
      decoration: glassCard(radius: 16, opacity: 0.94),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.raspberry, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 72),
            child: SingleChildScrollView(
              child: Text(
                text,
                style: const TextStyle(color: AppColors.ink, fontSize: 13, height: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「ログ」：Bot の記録（チャット）を開く。普段は使わない補助の機能なので、小さく控えめに出す。
class BattleLogButton extends StatelessWidget {
  const BattleLogButton({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.receipt_long_rounded, size: 14),
      label: const Text('ログ'),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.inkSoft,
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 12),
      ),
    );
  }
}

/// 「戦闘を閉じる」（緊急用）。目立たない小さな文字にして、誤って押さないようにする。
/// 押すと確認を出す（確認は画面側）。
class BattleEmergencyClose extends StatelessWidget {
  const BattleEmergencyClose({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.power_settings_new_rounded, size: 14),
      label: const Text('戦闘を閉じる'),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.inkSoft,
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontSize: 12),
      ),
    );
  }
}

/// 名前で選ぶ選択肢（スキル・対象・武器など）。押すと ?s 番号 を送る。
/// 複数選べる案内（maxSelections が 2 以上）では、選んでから「決める」を押す。
class BattleChoicePanel extends StatefulWidget {
  const BattleChoicePanel({
    super.key,
    required this.choices,
    required this.maxSelections,
    required this.onSend,
  });

  final List<BattleChoice> choices;
  final int maxSelections;

  /// 送るコマンド（例：?s 1、複数なら ?s 1 2）。
  final ValueChanged<String> onSend;

  @override
  State<BattleChoicePanel> createState() => _BattleChoicePanelState();
}

class _BattleChoicePanelState extends State<BattleChoicePanel> {
  final List<String> _picked = [];

  bool get _multi => widget.maxSelections > 1;

  void _tap(BattleChoice choice) {
    if (!_multi) {
      widget.onSend('?s ${choice.value}');
      return;
    }
    setState(() {
      if (_picked.contains(choice.value)) {
        _picked.remove(choice.value);
      } else if (_picked.length < widget.maxSelections) {
        _picked.add(choice.value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: glassCard(radius: 16, opacity: 0.94),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final choice in widget.choices)
                _ChoiceChip(
                  label: choice.label,
                  selected: _picked.contains(choice.value),
                  onTap: () => _tap(choice),
                ),
            ],
          ),
          if (_multi) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${_picked.length}／${widget.maxSelections} 選択中',
                    style: const TextStyle(color: AppColors.inkSoft, fontSize: 12),
                  ),
                ),
                BattlePillButton(
                  label: '決める',
                  style: 'primary',
                  onTap: _picked.isEmpty ? null : () => widget.onSend('?s ${_picked.join(' ')}'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: selected ? AppColors.gradient : null,
          color: selected ? null : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: selected ? null : Border.all(color: AppColors.blush, width: 1.5),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : AppColors.raspberry,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 名前つきのボタンを並べる（案内が出したボタン・戦闘の開始や終了など）。
class BattleButtonRow extends StatelessWidget {
  const BattleButtonRow({super.key, required this.buttons, required this.onSend});

  final List<BattlePromptButton> buttons;
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final button in buttons)
          BattlePillButton(
            label: button.label,
            style: button.style,
            onTap: () => onSend(button.command),
          ),
      ],
    );
  }
}

/// 丸いボタン。style は primary / success（塗りつぶし）、secondary（白）、danger（赤い枠）。
class BattlePillButton extends StatelessWidget {
  const BattlePillButton({super.key, required this.label, required this.style, required this.onTap});

  final String label;
  final String style;

  /// null のときは押せない（薄く表示する）。
  final VoidCallback? onTap;

  bool get _filled => style == 'primary' || style == 'success';
  bool get _danger => style == 'danger';

  @override
  Widget build(BuildContext context) {
    final foreground = _filled
        ? Colors.white
        : _danger
            ? AppColors.danger
            : AppColors.raspberry;
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 38,
          decoration: BoxDecoration(
            gradient: _filled ? AppColors.gradient : null,
            color: _filled ? null : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: _filled
                ? null
                : Border.all(color: _danger ? AppColors.danger : AppColors.blush, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Center(
                child: Text(
                  label,
                  style: TextStyle(color: foreground, fontSize: 13, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 行動のボタン。何をするかが分かるよう、名前と一言の説明を付ける。
class BattleActionBar extends StatelessWidget {
  const BattleActionBar({super.key, required this.onSend, this.skip = const {}});

  final ValueChanged<String> onSend;

  /// 案内のボタンに同じものがあるときは出さない（コマンドで判定する）。
  final Set<String> skip;

  static const _actions = [
    _Action(label: '宣言', caption: 'スキルを選ぶ', command: '?dec', icon: Icons.edit_note_rounded),
    _Action(label: '行動終了', caption: '番を終える', command: '?end', icon: Icons.skip_next_rounded),
    _Action(label: '取消', caption: '直前を取り消す', command: '?n', icon: Icons.undo_rounded),
    _Action(label: '状況', caption: '今の状態を見る', command: '?battle status', icon: Icons.visibility_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: glassCard(radius: 16, opacity: 0.94),
      child: Row(
        children: [
          for (final action in _actions)
            if (!skip.contains(action.command))
              Expanded(
                child: _ActionTile(
                  action: action,
                  onTap: () => onSend(action.command),
                ),
              ),
        ],
      ),
    );
  }
}

class _Action {
  const _Action({required this.label, required this.caption, required this.command, required this.icon});

  final String label;
  final String caption;
  final String command;
  final IconData icon;
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.action, required this.onTap});

  final _Action action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: Colors.transparent,
        child: Ink(
          height: 56,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.blush, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(action.icon, size: 18, color: AppColors.raspberry),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    action.label,
                    style: const TextStyle(color: AppColors.raspberry, fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    action.caption,
                    style: const TextStyle(color: AppColors.inkSoft, fontSize: 9.5),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
