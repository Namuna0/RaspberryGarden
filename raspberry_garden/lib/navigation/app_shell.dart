import 'package:flutter/material.dart';

import '../pages/adventure_page.dart';
import '../pages/area_map_page.dart';
import '../pages/battle_page.dart';
import '../pages/character_creation_page.dart';
import '../pages/character_text_page.dart';
import '../pages/chat_page.dart';
import '../pages/database_page.dart';
import '../pages/rules_page.dart';
import '../session/app_session.dart';
import '../widgets/character/character_action_sheets.dart';
import 'app_section.dart';
import 'side_menu.dart';

/// アプリの骨組み。画面は AppSection の順に IndexedStack で持ち、切り替えても状態を失わない。
class AppShell extends StatefulWidget {
  const AppShell({super.key, required this.session});

  final AppSession session;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with SingleTickerProviderStateMixin {
  /// 右端からこの幅の中で左へなぞると、メニューが開く。
  static const double _edgeWidth = 40;

  late final AnimationController _menu = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );

  AppSection _section = AppSection.chat;

  @override
  void dispose() {
    _menu.dispose();
    super.dispose();
  }

  void _open() => _menu.forward();

  void _close() => _menu.reverse();

  void _show(AppSection section) {
    _close();
    setState(() => _section = section);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          IndexedStack(
            index: _section.index,
            children: [for (final section in AppSection.values) _page(section)],
          ),
          Positioned(
            top: 0,
            bottom: 0,
            right: 0,
            width: _edgeWidth,
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onHorizontalDragUpdate: (d) {
                if (d.delta.dx < -2) _open();
              },
            ),
          ),
          SideMenu(
            animation: _menu,
            selected: _section,
            onSelect: _show,
            onClose: _close,
          ),
        ],
      ),
    );
  }

  Widget _page(AppSection section) {
    final session = widget.session;
    final active = _section == section;
    return switch (section) {
      AppSection.adventure => AdventurePage(
          session: session,
          active: active,
          onOpenMenu: _open,
          onOpenBattle: () => _show(AppSection.battle),
        ),
      AppSection.areaMap => AreaMapPage(
          session: session,
          active: active,
          onOpenMenu: _open,
        ),
      AppSection.chat => ChatPage(session: session, onOpenMenu: _open),
      AppSection.rules => RulesPage(onOpenMenu: _open),
      AppSection.creation => CharacterCreationPage(
          session: session,
          onOpenMenu: _open,
          onCreated: (_) => _show(AppSection.status),
        ),
      AppSection.search => DatabasePage(session: session, onOpenMenu: _open),
      AppSection.battle => BattlePage(session: session, onOpenMenu: _open),
      AppSection.status => CharacterTextPage(
          session: session,
          title: section.label,
          icon: section.icon,
          active: active,
          sections: const [
            CharacterSection('ステータス', '/api/character/status'),
            CharacterSection('リソース', '/api/character/resources'),
          ],
          footerBuilder: statusFooter,
          onOpenMenu: _open,
        ),
      AppSection.inventory => CharacterTextPage(
          session: session,
          title: section.label,
          icon: section.icon,
          active: active,
          sections: const [CharacterSection('所有品', inventoryPath)],
          pageCommand: '?set stgpage',
          footerBuilder: inventoryFooter,
          onOpenMenu: _open,
        ),
      AppSection.equipment => CharacterTextPage(
          session: session,
          title: section.label,
          icon: section.icon,
          active: active,
          sections: const [CharacterSection('装備', equipmentPath)],
          pageCommand: '?set eqppage',
          footerBuilder: (context, actions) => equipmentFooter(context, session, actions),
          onOpenMenu: _open,
        ),
    };
  }
}
