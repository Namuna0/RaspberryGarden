import 'package:flutter/material.dart';

import '../../controllers/chat_controller.dart';
import '../../theme/app_theme.dart';

/// チャットで発言する場所を選ぶ、2つ並びの切り替え（Bot の部屋／今いるエリア）。
class ChatTargetSwitch extends StatelessWidget {
  const ChatTargetSwitch({
    super.key,
    required this.target,
    required this.onChanged,
  });

  final ChatTarget target;
  final ValueChanged<ChatTarget> onChanged;

  static const labels = {ChatTarget.bot: 'Botの部屋', ChatTarget.area: '今いるエリア'};

  static const icons = {
    ChatTarget.bot: Icons.forum_rounded,
    ChatTarget.area: Icons.place_rounded,
  };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: glassCard(radius: 20),
      child: Row(
        children: [
          for (final value in ChatTarget.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: value == target,
                child: _Segment(
                  label: labels[value]!,
                  icon: icons[value]!,
                  selected: value == target,
                  onTap: () => onChanged(value),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.onAccent : AppColors.raspberry;
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: selected ? AppColors.gradient : null,
          borderRadius: BorderRadius.circular(17),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: selected ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: color),
                const SizedBox(width: 5),
                Flexible(
                  child: Text(
                    label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: color,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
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
