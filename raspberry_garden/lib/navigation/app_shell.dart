import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../api/api_client.dart';
import '../pages/achievement_page.dart';
import '../pages/activity_page.dart';
import '../pages/admin_page.dart';
import '../pages/adventure_page.dart';
import '../pages/area_map_page.dart';
import '../pages/battle_page.dart';
import '../pages/character_creation_page.dart';
import '../pages/character_text_page.dart';
import '../pages/chat_page.dart';
import '../pages/database_page.dart';
import '../pages/farm_page.dart';
import '../pages/farm_record_page.dart';
import '../pages/home_page.dart';
import '../pages/placeholder_page.dart';
import '../pages/player_record_page.dart';
import '../pages/rules_page.dart';
import '../session/app_session.dart';
import '../utils/app_lifecycle.dart';
import '../widgets/character/character_action_sheets.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/page_header.dart';
import 'app_section.dart';
import 'page_fade.dart';
import 'side_menu.dart';
import 'status_tabs.dart';

/// アプリの骨組み。画面は AppSection の順に IndexedStack で持ち、切り替えても状態を失わない。
class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.session,
    this.initial = AppSection.home,
    this.intro = false,
  });

  final AppSession session;

  /// 最初に出す画面。
  final AppSection initial;

  /// タイトルの画面から来たか（ホームの登場の演出を一度だけ流す）。
  final bool intro;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with TickerProviderStateMixin {
  /// 右端からこの幅の中で左へなぞると、メニューが開く。
  static const double _edgeWidth = 40;

  late final AnimationController _menu = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 250),
  );

  /// ページからページへ切り替えるときに重ねる背景の絵。絵だけになったら [_next] に替える。
  late final PageVeil _veil = PageVeil(this, onCovered: _turnPage);

  /// 演出の途中で、これから出すページ。無ければ null。
  AppSection? _next;

  /// 新しいページの読み込みが終わるのを、少しずつ間をあけて確かめる。待っていなければ null。
  Timer? _loading;

  /// 読み込みを確かめる間隔と、続けて何回静かなら終わったとみなすか（続けて読むページや、描き直しの分を待つ）。
  static const _loadingCheck = Duration(milliseconds: 50);
  static const _quietChecks = 3;

  /// これより長く待ったら、くるくるが見えているとみなす。
  static const _spinnerSeen = Duration(milliseconds: 300);

  /// 返事と画像を待つ上限。過ぎたら、読み込み中のまま開く（画像は、出なくてもページは使えるので短め）。
  static const _loadingLimit = Duration(seconds: 20);
  static const _imageLimit = Duration(seconds: 5);

  late AppSection _section = widget.initial;

  /// 一度でも開いた画面。開くまでは作らない（起動時に全画面のデータや大きな地図を読まない）。
  late final _visited = <AppSection>{widget.initial};

  /// ログアウトするたびに増やし、前のキャラクターの内容が残らないよう、全部の画面を作り直す。
  int _generation = 0;

  /// アプリが前に出ているか。裏に回ったら、どの画面も読み直しを止める（通信と電池を使わない）。
  bool _foreground = appInForeground(SchedulerBinding.instance.lifecycleState);

  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) {
        final foreground = appInForeground(state);
        if (foreground != _foreground) setState(() => _foreground = foreground);
      },
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _menu.dispose();
    _loading?.cancel();
    _veil.dispose();
    super.dispose();
  }

  void _open() => _menu.forward();

  void _close() => _menu.reverse();

  void _goHome() => _show(AppSection.home);

  /// メニューの「ログアウト」。誰でログインしているかを確かめてから行い、ホームに戻る。
  Future<void> _logout() async {
    _close();
    void notice(String text) => ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text)));
    final session = widget.session;
    final String name;
    try {
      final current = await session.character.current(me: session.userId);
      if (!mounted) return;
      if (!current.loggedIn) return notice('ログインしていません。');
      name = current.name ?? '';
    } catch (e) {
      debugPrint('logout check error: $e');
      if (mounted) notice(failureText('ログアウトできませんでした', e));
      return;
    }
    if (!await confirmLogout(context, session, name) || !mounted) return;
    _clearVeil();
    setState(() {
      _generation++;
      _section = AppSection.home;
      _visited
        ..clear()
        ..add(AppSection.home);
    });
    notice('ログアウトしました。');
  }

  void _show(AppSection section) {
    _close();
    if (section == _section) {
      // 替わる前に元のページを選び直したら、重ねかけた絵を消すだけ
      if (_next != null) setState(() => _next = null);
      if (_loading == null) _veil.uncover();
      return;
    }
    // ホームとの行き来、キャラクター記録の中の切り替え、「動きを減らす」設定のときは、すぐに替える
    if (section == AppSection.home ||
        _section == AppSection.home ||
        section.menuSection == _section.menuSection ||
        MediaQuery.disableAnimationsOf(context)) {
      _clearVeil();
      _swap(section);
      return;
    }
    setState(() => _next = section);
    if (_veil.covered) {
      _turnPage();
    } else {
      _veil.cover();
    }
  }

  void _clearVeil() {
    _next = null;
    _loading?.cancel();
    _loading = null;
    _veil.clear();
  }

  /// 背景だけになったところでページを替え、読み込みが終わったら透かしていく。
  void _turnPage() {
    final next = _next;
    if (next == null) return;
    _next = null;
    final api = widget.session.api;
    final images = PaintingBinding.instance.imageCache;
    final mark = api.mark;
    final before = images.pendingImageCount;
    _swap(next);
    _veil.waiting = true;
    _loading?.cancel();
    var checks = 0;
    var quiet = 0;
    // くるくるがはっきり見えるほど待ったら、消えるのを待ってから開く（待ち始めの短いあいだは、ほとんど見えない）
    var need = _quietChecks;
    _loading = Timer.periodic(_loadingCheck, (timer) {
      checks++;
      final waited = _loadingCheck * checks;
      final late = waited >= _loadingLimit;
      final busy =
          api.busySince(mark) ||
          (waited < _imageLimit && images.pendingImageCount > before);
      quiet = busy && !late ? 0 : quiet + 1;
      if (quiet == 0 && waited > _spinnerSeen) {
        need =
            _quietChecks +
            PageFade.spinnerOut.inMilliseconds ~/ _loadingCheck.inMilliseconds;
      }
      _veil.waiting = quiet < _quietChecks;
      if (quiet < need) return;
      timer.cancel();
      _loading = null;
      _veil.uncover();
    });
  }

  void _swap(AppSection section) => setState(() {
    _section = section;
    _visited.add(section);
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 各ページの見出しの木苺を押すと、ホームへ戻る
          // 重ねた絵の濃さが変わるたびにページまで描き直さないよう、別々に描く
          RepaintBoundary(
            child: HomeLink(
              onHome: _goHome,
              child: IndexedStack(
                key: ValueKey(_generation),
                index: _section.index,
                children: [
                  for (final section in AppSection.values)
                    _visited.contains(section)
                        ? _page(section)
                        : const SizedBox.shrink(),
                ],
              ),
            ),
          ),
          RepaintBoundary(child: PageFade(veil: _veil)),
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
            selected: _next ?? _section,
            onSelect: _show,
            onClose: _close,
            onLogout: _logout,
          ),
        ],
      ),
    );
  }

  /// ステータスの仲間の画面の切り替え（ステータス・所有品・装備・農地記録・ハウジング記録・アチーブメント）。
  Widget _statusTabs(AppSection section) =>
      StatusTabs(selected: section, onSelect: _show);

  Widget _page(AppSection section) {
    final session = widget.session;
    final active = _foreground && _section == section;
    return switch (section) {
      AppSection.home => HomePage(
        session: session,
        active: active,
        intro: widget.intro && _generation == 0,
        onOpenMenu: _open,
        onOpen: _show,
      ),
      AppSection.adventure => AdventurePage(
        session: session,
        active: active,
        onOpenMenu: _open,
      ),
      AppSection.areaMap => AreaMapPage(
        session: session,
        active: active,
        onOpenMenu: _open,
      ),
      AppSection.chat => ChatPage(
        session: session,
        active: active,
        onOpenMenu: _open,
      ),
      AppSection.activity => ActivityPage(
        session: session,
        active: active,
        onOpenMenu: _open,
      ),
      AppSection.playerRecord => PlayerRecordPage(
        session: session,
        active: active,
        onOpenMenu: _open,
      ),
      AppSection.achievement => AchievementPage(
        session: session,
        title: AppSection.status.label,
        icon: AppSection.status.icon,
        subHeader: _statusTabs(section),
        active: active,
        onOpenMenu: _open,
      ),
      // 中身は今後決める（仮の画面）。記録の画面はステータスの仲間
      AppSection.housingRecord => PlaceholderPage(
        title: AppSection.status.label,
        icon: AppSection.status.icon,
        name: section.label,
        onOpenMenu: _open,
        subHeader: _statusTabs(section),
      ),
      AppSection.farmRecord => FarmRecordPage(
        session: session,
        title: AppSection.status.label,
        icon: AppSection.status.icon,
        subHeader: _statusTabs(section),
        active: active,
        onOpenMenu: _open,
      ),
      AppSection.farm => FarmPage(
        session: session,
        active: active,
        onOpenMenu: _open,
      ),
      AppSection.rules => RulesPage(onOpenMenu: _open),
      AppSection.admin => AdminPage(session: session, onOpenMenu: _open),
      AppSection.creation => CharacterCreationPage(
        session: session,
        onOpenMenu: _open,
        onCreated: (_) => _show(AppSection.status),
      ),
      AppSection.search => DatabasePage(session: session, onOpenMenu: _open),
      AppSection.battle => BattlePage(
        session: session,
        active: active,
        onOpenMenu: _open,
        onOpenAdventure: () => _show(AppSection.adventure),
      ),
      AppSection.status => CharacterTextPage(
        session: session,
        title: AppSection.status.label,
        icon: AppSection.status.icon,
        subHeader: _statusTabs(section),
        active: active,
        sections: const [
          CharacterSection('ステータス', '/api/character/status'),
          // リソース（HP・SP など）は装備のページごとの値なので、ここには出さない
          // 特殊ステート（宿・クエスト・採取の回数、行動不能）は活動の画面に出す
        ],
        editor: StatusEditor(session),
        showIcon: true,
        showBetaSwitch: true,
        onOpenMenu: _open,
      ),
      AppSection.inventory => CharacterTextPage(
        session: session,
        title: AppSection.status.label,
        icon: AppSection.status.icon,
        subHeader: _statusTabs(section),
        active: active,
        sections: const [CharacterSection('所有品', inventoryPath)],
        pageCommand: '?set stgpage',
        editor: const InventoryEditor(),
        onOpenMenu: _open,
      ),
      AppSection.equipment => CharacterTextPage(
        session: session,
        title: AppSection.status.label,
        icon: AppSection.status.icon,
        subHeader: _statusTabs(section),
        active: active,
        sections: const [CharacterSection('装備', equipmentPath)],
        pageCommand: '?set eqppage',
        editor: EquipmentEditor(session),
        onOpenMenu: _open,
      ),
    };
  }
}
