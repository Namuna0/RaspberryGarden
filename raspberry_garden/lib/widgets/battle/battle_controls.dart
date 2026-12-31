import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../wallpaper_label.dart';

/// 「ログ」：Bot の記録（チャット）を開く。普段は使わない補助の機能なので、小さく控えめに出す。
/// onTap が null のときは押せない（処理中など）。
class BattleLogButton extends StatelessWidget {
  const BattleLogButton({super.key, required this.onTap});

  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.receipt_long_rounded, size: 14),
      label: const Text('ログ'),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.inkSoft,
        backgroundColor: wallpaperPlate,
        disabledBackgroundColor: wallpaperPlate,
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
      ),
    );
  }
}

/// 「降参」（代表者だけが宣言できる）。誤って押さないように、目立たない小さな文字にする。押すと確認を出す（確認は画面側）。
class BattleSurrender extends StatelessWidget {
  const BattleSurrender({super.key, required this.onTap});

  /// null のときは押せない（処理中）。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      onPressed: onTap,
      icon: const Icon(Icons.flag_outlined, size: 14),
      label: const Text('降参'),
      style: TextButton.styleFrom(
        foregroundColor: AppColors.inkSoft,
        backgroundColor: wallpaperPlate,
        disabledBackgroundColor: wallpaperPlate,
        visualDensity: VisualDensity.compact,
        textStyle: const TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12),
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
      decoration: glassCard(radius: 16, opacity: 0.54),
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
                  // 選べる数がいっぱいのときは、まだ選んでいない案は押せなくする（選んだ案は外せる）。
                  onTap: _multi && !_picked.contains(choice.value) && _picked.length >= widget.maxSelections
                      ? null
                      : () => _tap(choice),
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
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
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

  /// null のときは押せない（薄く表示する）。
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: onTap == null ? 0.4 : 1,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: selected ? AppColors.gradient : null,
            color: selected ? null : Colors.white,
            borderRadius: BorderRadius.circular(14),
            // 選んでも大きさが変わらないように、枠の幅は残す
            border: Border.all(color: selected ? Colors.transparent : AppColors.blush, width: 1.5),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? AppColors.onAccent : AppColors.raspberry,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 自動の戦闘で処理できないスキルの名前と理由（読むだけで、押せない）。
class BattleUnavailablePanel extends StatelessWidget {
  const BattleUnavailablePanel({super.key, required this.skills});

  final List<UnavailableSkill> skills;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: glassCard(radius: 16, opacity: 0.54),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '自動の戦闘では使えないスキル',
            style: TextStyle(color: AppColors.inkSoft, fontSize: 12, fontWeight: FontWeight.bold),
          ),
          for (final skill in skills) ...[
            const SizedBox(height: 8),
            Text(
              skill.label,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 13, fontWeight: FontWeight.bold),
            ),
            Text(
              skill.reason,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

/// 続けて宣言する回数や、まとめて受注する数を選ぶ欄（宣言の確認の窓の中。選んだものに色を付ける）。
class BattleCountPanel extends StatelessWidget {
  const BattleCountPanel({
    super.key,
    required this.label,
    this.unit = '回',
    required this.count,
    required this.maxCount,
    required this.onSend,
  });

  /// この数までは、すべての数を並べる。もっと多ければ、増減と入力で決める（BattleCountStepper）。
  static const listLimit = 10;

  final String label;
  final String unit;
  final int count;
  final int maxCount;

  /// 送るコマンド（例：?count 3）。
  final ValueChanged<String> onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: glassCard(radius: 16, opacity: 0.54),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
          ),
          const SizedBox(height: 6),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (var n = 1; n <= maxCount; n++)
                _ChoiceChip(
                  label: '$n$unit',
                  selected: n == count,
                  onTap: () => onSend('?count $n'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 名前つきのボタンを並べる（案内が出したボタン・戦闘の開始や終了など）。
class BattleButtonRow extends StatelessWidget {
  const BattleButtonRow({super.key, required this.buttons, required this.onSend, this.enabled});

  final List<BattlePromptButton> buttons;
  final ValueChanged<String> onSend;

  /// 押せるか。無ければ、どれも押せる。
  final bool Function(BattlePromptButton)? enabled;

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
            onTap: enabled?.call(button) ?? true ? () => onSend(button.command) : null,
          ),
      ],
    );
  }
}

/// 丸いボタン。style は primary / success（塗りつぶし）、secondary（白）、danger（赤い枠）。
class BattlePillButton extends StatelessWidget {
  const BattlePillButton({
    super.key,
    required this.label,
    required this.style,
    required this.onTap,
    this.onLongPress,
    this.compact = false,
  });

  final String label;
  final String style;

  /// 1行にいくつも並べる短い名前のボタンか（左右の余白を詰める）。
  final bool compact;

  /// null のときは押せない（薄く表示する）。
  final VoidCallback? onTap;

  /// 長押ししたとき（詳細を見るなど）。押せないときも働く。
  final VoidCallback? onLongPress;

  bool get _filled => style == 'primary' || style == 'success';
  bool get _danger => style == 'danger';

  @override
  Widget build(BuildContext context) {
    final foreground = _filled
        ? AppColors.onAccent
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
            onLongPress: onLongPress,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 2 : 14),
              child: Center(
                child: Text(
                  label,
                  softWrap: !compact,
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

  // 取消は案内のボタンで出し、状況は戦場の絵で見えるので、ここには自分の番の操作だけを置く。
  static const _actions = [
    _Action(label: '宣言', caption: 'スキルを選ぶ', command: '?dec', icon: Icons.edit_note_rounded),
    _Action(label: '行動終了', caption: '番を終える', command: '?end', icon: Icons.skip_next_rounded),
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
                    style: TextStyle(color: AppColors.raspberry, fontSize: 12.5, fontWeight: FontWeight.bold),
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    action.caption,
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 9.5),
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
