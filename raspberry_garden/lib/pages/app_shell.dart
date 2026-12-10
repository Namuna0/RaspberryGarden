import 'package:flutter/material.dart';
import '../theme/app_theme.dart';
import 'battle_page.dart';
import 'character_login_page.dart';
import 'character_text_page.dart';
import 'database_searcher.dart';
import 'home_menu_page.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell>
    with SingleTickerProviderStateMixin {
  static const double _menuWidth = 240;
  static const double _edgeThreshold = 40;

  late final AnimationController _menuAnim;
  int _pageIndex = 0;

  @override
  void initState() {
    super.initState();
    _menuAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
  }

  @override
  void dispose() {
    _menuAnim.dispose();
    super.dispose();
  }

  void _openMenu() => _menuAnim.forward();

  void _closeMenu() => _menuAnim.reverse();

  void _switchPage(int index) {
    _closeMenu();
    setState(() => _pageIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          IndexedStack(
            index: _pageIndex,
            children: [
              HomeMenuPage(onOpenMenu: _openMenu),
              DatabaseSearcher(onOpenMenu: _openMenu),
              BattlePage(onOpenMenu: _openMenu),
              CharacterLoginPage(active: _pageIndex == 3, onOpenMenu: _openMenu),
              CharacterTextPage(
                title: 'ステータス',
                icon: Icons.person_rounded,
                active: _pageIndex == 4,
                sections: const [
                  CharacterSection('ステータス', '/api/character/status'),
                  CharacterSection('リソース', '/api/character/resources'),
                ],
                onOpenMenu: _openMenu,
                onGoLogin: () => _switchPage(3),
              ),
              CharacterTextPage(
                title: '装備',
                icon: Icons.checkroom_rounded,
                active: _pageIndex == 5,
                sections: const [CharacterSection('装備', '/api/character/equipment')],
                onOpenMenu: _openMenu,
                onGoLogin: () => _switchPage(3),
              ),
              CharacterTextPage(
                title: '所有品',
                icon: Icons.inventory_2_rounded,
                active: _pageIndex == 6,
                pageable: true,
                sections: const [CharacterSection('所有品', '/api/character/inventory')],
                onOpenMenu: _openMenu,
                onGoLogin: () => _switchPage(3),
              ),
            ],
          ),
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: _edgeThreshold,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragUpdate: (d) {
                if (d.delta.dx < -2) _openMenu();
              },
            ),
          ),
          AnimatedBuilder(
            animation: _menuAnim,
            builder: (_, __) {
              if (_menuAnim.value == 0) return const SizedBox.shrink();
              final slide = CurvedAnimation(
                parent: _menuAnim,
                curve: Curves.easeOut,
              );
              return Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onTap: _closeMenu,
                    child: Container(
                      color: AppColors.ink.withValues(alpha: 0.25 * _menuAnim.value),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    bottom: 0,
                    right: _menuWidth * (slide.value - 1),
                    width: _menuWidth,
                    child: GestureDetector(
                      onHorizontalDragUpdate: (d) {
                        if (d.delta.dx > 2) _closeMenu();
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          color: AppColors.cream.withValues(alpha: 0.96),
                          borderRadius: const BorderRadius.horizontal(left: Radius.circular(28)),
                          boxShadow: [
                            BoxShadow(color: AppColors.raspberry.withValues(alpha: 0.2), blurRadius: 24),
                          ],
                        ),
                        padding: EdgeInsets.only(
                          top: MediaQuery.of(context).padding.top + 24,
                          bottom: 16,
                          left: 12,
                          right: 12,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Padding(
                              padding: EdgeInsets.fromLTRB(8, 0, 8, 4),
                              child: Text(
                                '🍓 Raspberry Garden',
                                style: TextStyle(
                                  color: AppColors.raspberry,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const Padding(
                              padding: EdgeInsets.fromLTRB(8, 0, 8, 12),
                              child: Text('メニュー', style: TextStyle(color: AppColors.inkSoft, fontSize: 12)),
                            ),
                            _MenuItem(
                              icon: Icons.chat_bubble_rounded,
                              label: 'チャット',
                              selected: _pageIndex == 0,
                              onTap: () => _switchPage(0),
                            ),
                            const SizedBox(height: 6),
                            _MenuItem(
                              icon: Icons.auto_stories_rounded,
                              label: 'データ検索',
                              selected: _pageIndex == 1,
                              onTap: () => _switchPage(1),
                            ),
                            const SizedBox(height: 6),
                            _MenuItem(
                              icon: Icons.shield_rounded,
                              label: 'バトル',
                              selected: _pageIndex == 2,
                              onTap: () => _switchPage(2),
                            ),
                            const SizedBox(height: 6),
                            _MenuItem(
                              icon: Icons.login_rounded,
                              label: 'ログイン',
                              selected: _pageIndex == 3,
                              onTap: () => _switchPage(3),
                            ),
                            const SizedBox(height: 6),
                            _MenuItem(
                              icon: Icons.person_rounded,
                              label: 'ステータス',
                              selected: _pageIndex == 4,
                              onTap: () => _switchPage(4),
                            ),
                            const SizedBox(height: 6),
                            _MenuItem(
                              icon: Icons.checkroom_rounded,
                              label: '装備',
                              selected: _pageIndex == 5,
                              onTap: () => _switchPage(5),
                            ),
                            const SizedBox(height: 6),
                            _MenuItem(
                              icon: Icons.inventory_2_rounded,
                              label: '所有品',
                              selected: _pageIndex == 6,
                              onTap: () => _switchPage(6),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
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
    final color = selected ? Colors.white : AppColors.ink;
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
                  style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
