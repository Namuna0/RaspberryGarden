import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'app_section.dart';

/// 右から出てくるメニュー。幕の部分をタップするか、右へなぞると閉じる。
class SideMenu extends StatelessWidget {
  const SideMenu({
    super.key,
    required this.animation,
    required this.selected,
    required this.onSelect,
    required this.onClose,
  });

  static const double width = 240;

  /// 開く・閉じるアニメーション（0 で閉じ、1 で開く）。
  final Animation<double> animation;

  /// 今表示している画面（その項目を濃く出す）。
  final AppSection selected;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) {
        if (animation.value == 0) return const SizedBox.shrink();
        final slide = Curves.easeOut.transform(animation.value);
        return Stack(
          fit: StackFit.expand,
          children: [
            GestureDetector(
              onTap: onClose,
              child: Container(color: AppColors.ink.withValues(alpha: 0.25 * animation.value)),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              right: width * (slide - 1),
              width: width,
              child: GestureDetector(
                onHorizontalDragUpdate: (d) {
                  if (d.delta.dx > 2) onClose();
                },
                child: _Panel(
                  top: MediaQuery.of(context).padding.top + 24,
                  selected: selected,
                  onSelect: onSelect,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.top, required this.selected, required this.onSelect});

  final double top;
  final AppSection selected;
  final ValueChanged<AppSection> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.cream.withValues(alpha: 0.96),
        borderRadius: const BorderRadius.horizontal(left: Radius.circular(28)),
        boxShadow: [
          BoxShadow(color: AppColors.raspberry.withValues(alpha: 0.2), blurRadius: 24),
        ],
      ),
      padding: EdgeInsets.only(top: top, bottom: 16, left: 12, right: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 4),
            child: Text(
              '🍓 Raspberry Garden',
              style: TextStyle(color: AppColors.raspberry, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
            child: Text('メニュー', style: TextStyle(color: AppColors.inkSoft, fontSize: 12)),
          ),
          // 画面が増えても低い端末で溢れないよう、項目の並びはスクロールできるようにする
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final section in AppSection.values) ...[
                    if (section != AppSection.values.first) const SizedBox(height: 6),
                    _MenuItem(
                      icon: section.icon,
                      label: section.label,
                      selected: section == selected,
                      onTap: () => onSelect(section),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.icon,
    required this.label,
    required this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: Ink(
        decoration: BoxDecoration(
          gradient: selected ? AppColors.gradient : null,
          color: selected ? null : AppColors.blush.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(22),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Icon(icon, color: selected ? Colors.white : AppColors.raspberry, size: 20),
                const SizedBox(width: 12),
                Text(
                  label,
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.ink,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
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
