import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../widgets/garden_ornament.dart';
import 'app_section.dart';

/// 右から出てくるメニュー。幕のタップ・右スワイプ・閉じるボタンに対応。
class SideMenu extends StatelessWidget {
  const SideMenu({
    super.key,
    required this.animation,
    required this.selected,
    required this.onSelect,
    required this.onClose,
    this.onLogout,
  });

  static const double width = 292;
  final VoidCallback? onLogout;
  final Animation<double> animation;
  final AppSection selected;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final panelWidth = (MediaQuery.sizeOf(context).width * .86).clamp(
      0.0,
      width,
    );
    return AnimatedBuilder(
      animation: animation,
      child: GestureDetector(
        onHorizontalDragUpdate: (d) {
          if (d.delta.dx > 2) onClose();
        },
        child: _Panel(
          selected: selected,
          onSelect: onSelect,
          onClose: onClose,
          onLogout: onLogout,
        ),
      ),
      builder: (context, panel) {
        if (animation.value == 0) return const SizedBox.shrink();
        final slide = Curves.easeOutCubic.transform(animation.value);
        return Stack(
          fit: StackFit.expand,
          children: [
            ModalBarrier(
              onDismiss: onClose,
              semanticsLabel: 'メニューを閉じる',
              color: AppColors.scrim.withValues(
                alpha: AppColors.scrim.a * animation.value,
              ),
            ),
            Positioned(
              top: 0,
              bottom: 0,
              right: panelWidth * (slide - 1),
              width: panelWidth,
              child: panel!,
            ),
          ],
        );
      },
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.selected,
    required this.onSelect,
    required this.onClose,
    required this.onLogout,
  });

  final VoidCallback? onLogout;
  final AppSection selected;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    const edge = BorderRadius.horizontal(left: Radius.circular(28));
    // 後ろの画面がうっすら透ける。動かしながら描くので、ぼかしは使わない。
    return Material(
      color: AppColors.cream.withValues(alpha: .84),
      borderRadius: edge,
      clipBehavior: Clip.antiAlias,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: Color(0xF2FFFFFF), width: 1.25),
          ),
          image: DecorationImage(
            image: AssetImage(AppColors.wallpaper),
            fit: BoxFit.cover,
            opacity: .14,
          ),
        ),
        child: SafeArea(
          left: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const GardenSprig(width: 54),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Raspberry Garden',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.raspberry,
                            ),
                          ),
                          Text(
                            'メニュー',
                            style: TextStyle(
                              fontSize: 19,
                              color: AppColors.inkSoft,
                              letterSpacing: 1,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onClose,
                      tooltip: '閉じる',
                      icon: Icon(Icons.close_rounded, color: AppColors.inkSoft),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const GardenDivider(),
                const SizedBox(height: 10),
                for (final section in AppSection.menu) ...[
                  if (section == AppSection.chat ||
                      section == AppSection.playerRecord ||
                      section == AppSection.adventure ||
                      section == AppSection.rules)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 6,
                      ),
                      child: Divider(height: 1),
                    ),
                  _MenuItem(
                    section: section,
                    selected: section == selected.menuSection,
                    onTap: () => onSelect(section),
                  ),
                  const SizedBox(height: 4),
                ],
                const SizedBox(height: 8),
                const GardenDivider(),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (onLogout != null)
                      TextButton.icon(
                        onPressed: onLogout,
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.inkSoft,
                        ),
                        icon: const Icon(Icons.logout_rounded, size: 18),
                        label: const Text('ログアウト'),
                      ),
                    const Expanded(child: SkinSwitcher()),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// メニューの下の、見た目（スキン）を切り換える小さなアイコン。苺色と黒を並べる。
class SkinSwitcher extends StatelessWidget {
  const SkinSwitcher({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppSkin>(
    valueListenable: AppSkins.current,
    builder: (context, current, _) => Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Text('見た目', style: TextStyle(fontSize: 11, color: AppColors.inkSoft)),
        const SizedBox(width: 6),
        for (final skin in AppSkin.values)
          _SkinDot(
            skin: skin,
            selected: skin == current,
            onTap: () => AppSkins.select(skin),
          ),
      ],
    ),
  );
}

class _SkinDot extends StatelessWidget {
  const _SkinDot({
    required this.skin,
    required this.selected,
    required this.onTap,
  });

  final AppSkin skin;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = SkinPalette.of(skin).swatch;
    return Semantics(
      button: true,
      selected: selected,
      label: '見た目：${skin.label}',
      child: InkResponse(
        key: ValueKey('skin-${skin.name}'),
        onTap: onTap,
        radius: 18,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              color: color,
              shape: BoxShape.circle,
              // 選んでいるスキンは、白い縁と外側の輪で示す
              border: Border.all(color: Colors.white, width: 2),
              boxShadow: [
                BoxShadow(
                  color: selected
                      ? AppColors.ink.withValues(alpha: 0.7)
                      : Colors.black12,
                  spreadRadius: selected ? 1.6 : 0.5,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({
    required this.section,
    required this.onTap,
    required this.selected,
  });

  final AppSection section;
  final VoidCallback onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: Ink(
          decoration: BoxDecoration(
            gradient: selected ? AppColors.gradient : null,
            borderRadius: radius,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: selected
                        ? Colors.white.withValues(alpha: .22)
                        : AppColors.petal,
                    child: Icon(
                      section.icon,
                      color: selected
                          ? AppColors.onAccent
                          : AppColors.raspberry,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      section.label,
                      style: TextStyle(
                        color: selected ? AppColors.onAccent : AppColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    selected
                        ? Icons.check_rounded
                        : Icons.chevron_right_rounded,
                    color: selected ? AppColors.onAccent : AppColors.inkSoft,
                    size: 18,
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
