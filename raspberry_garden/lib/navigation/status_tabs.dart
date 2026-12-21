import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_section.dart';

/// キャラクター記録の画面の中で選ぶ画面（ステータス・所有品・装備・農地記録・ハウジング記録・アチーブメント）の切り替え。
/// 見出しのすぐ下に、同じ幅で二段に並べる（横にはみ出さない）。
class StatusTabs extends StatelessWidget {
  const StatusTabs({super.key, required this.selected, required this.onSelect});

  final AppSection selected;
  final ValueChanged<AppSection> onSelect;

  @override
  Widget build(BuildContext context) {
    const sections = AppSection.statusGroup;
    final perRow = (sections.length + 1) ~/ 2;
    Widget row(int start) => Row(
      children: [
        for (var i = start; i < start + perRow; i++) ...[
          if (i > start) const SizedBox(width: 6),
          Expanded(
            child: i < sections.length
                ? _Tab(
                    section: sections[i],
                    selected: sections[i] == selected,
                    onTap: () => onSelect(sections[i]),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ],
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [row(0), const SizedBox(height: 6), row(perRow)],
    );
  }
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
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: selected
                ? BoxDecoration(
                    gradient: AppColors.gradient,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: Colors.white, width: 1.5),
                  )
                : glassCard(radius: 17, opacity: .86),
            // 狭い画面では、名前を縮めて一行に収める
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(section.icon, size: 16, color: color),
                    const SizedBox(width: 5),
                    Text(
                      section.tabLabel,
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
        ),
      ),
    );
  }
}
