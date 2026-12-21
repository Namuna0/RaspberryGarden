import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_section.dart';

/// ステータスの画面の中で選ぶ画面（ステータス・所有品・装備・農地記録・ハウジング記録・アチーブメント）の切り替え。
/// 見出しのすぐ下に横に並べる（入りきらなければ横に動かせる）。
class StatusTabs extends StatelessWidget {
  const StatusTabs({super.key, required this.selected, required this.onSelect});

  final AppSection selected;
  final ValueChanged<AppSection> onSelect;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (i, section) in AppSection.statusGroup.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          _Tab(
            section: section,
            selected: section == selected,
            onTap: () => onSelect(section),
          ),
        ],
      ],
    ),
  );
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.section,
    required this.selected,
    required this.onTap,
  });

  final AppSection section;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.onAccent : AppColors.raspberry;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(17),
          onTap: selected ? null : onTap,
          child: Ink(
            height: 34,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: selected
                ? BoxDecoration(
                    gradient: AppColors.gradient,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: Colors.white, width: 1.5),
                  )
                : glassCard(radius: 17, opacity: .86),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(section.icon, size: 16, color: color),
                const SizedBox(width: 5),
                Text(
                  section.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? AppColors.onAccent : AppColors.ink,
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
