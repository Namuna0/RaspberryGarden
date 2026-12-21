import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../api/api_client.dart';
import '../models/adventure_status.dart';
import '../models/home_summary.dart';
import '../navigation/app_section.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/home/home_effects.dart';
import '../widgets/home/home_parts.dart';

/// ホームの画面。庭の絵に薄い魔法陣を重ね、まん中に各画面の入口を輪に並べる。
/// 上にはキャラクターの今の様子（名前・レベル・リソース・現在地・精霊石・所持金・今日の残り回数）を出す。
/// ログインしていなければ、ログインの欄を出す。ログインのほかは何も書き換えない（読むだけ）。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.session,
    required this.onOpen,
    this.active = false,
    this.onOpenMenu,
  });

  final AppSession session;

  /// 入口を押したとき、その画面を開く。
  final ValueChanged<AppSection> onOpen;

  /// 今この画面が表示されているか。表示になったとき読み直し、隠れているあいだは演出を止める。
  final bool active;
  final VoidCallback? onOpenMenu;

  static const garden = 'assets/images/title_garden.webp';

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  /// セピア色（黒のスキンで、庭の色を抜く）。
  static const _sepia = ColorFilter.matrix(<double>[
    .393, .769, .189, 0, 0, //
    .349, .686, .168, 0, 0, //
    .272, .534, .131, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  /// 入口の輪に要る高さ。使える高さから上下の札を引いた残りがこれより低いときは、
  /// 輪を [_shortRing] の高さにして、全体を縦に動かせるようにする。
  static const double _minRing = 270;
  static const double _shortRing = 320;

  /// 輪のほかの札の高さの目安（ログイン中／ログインの欄を出しているとき）。
  static const double _fixedHeight = 200;
  static const double _guestFixedHeight = 350;

  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker;
  double _start = 0;
  bool _reduceMotion = false;

  HomeSummary _summary = const HomeSummary();
  bool _loaded = false;
  bool _loading = false;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _time.value =
          _start + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    });
    if (widget.active) _load();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncClock();
  }

  @override
  void didUpdateWidget(covariant HomePage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncClock();
    // ほかの画面での変化（ログイン・宣言の結果）を映すため、表示に切り替わったら読み直す
    if (widget.active && !oldWidget.active) _load();
  }

  /// 表示されているあいだだけ時計を進める（隠れているあいだは描き直さない）。
  void _syncClock() {
    final run = widget.active && !_reduceMotion;
    if (run && !_ticker.isActive) {
      _start = _time.value;
      _ticker.start();
    } else if (!run && _ticker.isActive) {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  /// キャラクターの今の様子を読む。ログインしていなければ、ログインの欄を出す。
  /// 1つが読めなくても、ほかは出す（読めなかった欄は出さない）。
  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    final session = widget.session;
    final me = session.userId;
    try {
      final current = await session.character.current(me: me);
      if (!current.loggedIn) {
        if (mounted) setState(() => _apply(const HomeSummary()));
        return;
      }
      Future<T?> read<T>(String what, Future<T> Function() load) async {
        try {
          return await load();
        } catch (e) {
          debugPrint('home read error ($what): $e');
          return null;
        }
      }

      Future<String> text(String path) async =>
          (await read(
            path,
            () => session.character.text(path: path, me: me),
          ))?.text ??
          '';

      final placeLoad = read<AdventureStatus>(
        'adventure',
        () => session.adventure.status(me: me),
      );
      final stonesLoad = read<int>(
        'spirit stones',
        () => session.character.spiritStones(me: me),
      );
      final texts = await Future.wait([
        text('/api/character/status'),
        text('/api/character/resources'),
        text('/api/character/inventory'),
        text('/api/character/appstate'),
      ]);
      final place = await placeLoad;
      final stones = await stonesLoad;
      if (!mounted) return;
      setState(
        () => _apply(
          HomeSummary(
            loggedIn: true,
            name: current.name ?? '',
            iconUrl: current.iconUrl,
            level: readHomeLevel(texts[0]),
            gauges: readHomeGauges(texts[1]),
            coins: readHomeCoins(texts[2]),
            spiritStones: stones,
            daily: readHomeDaily(texts[3]),
            down: readHomeDown(texts[3]),
            area: place?.area.name ?? '',
            battle: place?.battle ?? false,
            pendingGains: place?.gains.length ?? 0,
          ),
        ),
      );
    } on ApiException catch (e) {
      debugPrint('home load error: ${e.message}');
      if (mounted) setState(() => _failed = true);
    } catch (e) {
      debugPrint('home load error: $e');
      if (mounted) setState(() => _failed = true);
    } finally {
      _loading = false;
    }
  }

  void _apply(HomeSummary summary) {
    _summary = summary;
    _loaded = true;
    _failed = false;
  }

  void _open(AppSection section) => widget.onOpen(section);

  /// 上の札の2段目：現在地（または読み直し・キャラクター作成）と、精霊石・所持金。
  Widget _chips(HomeSummary s, bool guest) => Row(
    children: [
      // 左の札は、右の札を除いた幅いっぱいまで使う（長いエリア名をなるべく切らない）
      Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: _failed
              ? HomeChip(
                  icon: Icons.refresh_rounded,
                  label: '読み込めませんでした（押して読み直す）',
                  onTap: _load,
                )
              : guest
              ? HomeChip(
                  icon: Icons.person_add_alt_1_rounded,
                  label: 'キャラクター作成',
                  onTap: () => _open(AppSection.creation),
                  strong: true,
                )
              : s.area.isNotEmpty
              ? HomeChip(
                  icon: Icons.place_rounded,
                  label: s.area,
                  onTap: () => _open(AppSection.areaMap),
                  chevron: true,
                )
              : const SizedBox(height: 34),
        ),
      ),
      if (s.loggedIn) ...[
        const SizedBox(width: 6),
        Tooltip(
          message: '精霊石',
          child: HomeChip(
            icon: Icons.diamond_rounded,
            iconColor: const Color(0xFF58B7EE),
            label: s.spiritStones?.toString() ?? '-',
            semanticLabel: '精霊石 ${s.spiritStones ?? '-'}',
            onTap: () => _open(AppSection.inventory),
          ),
        ),
      ],
      if (s.coins.isNotEmpty) ...[
        const SizedBox(width: 6),
        HomeChip(
          icon: Icons.paid_rounded,
          iconColor: const Color(0xFFE9A93C),
          label: s.coins,
          onTap: () => _open(AppSection.inventory),
        ),
      ],
    ],
  );

  /// 札と入口の層。[height] は使える高さ。足りない（横向きの電話など）ときは、輪を決まった高さにして縦に動かせるようにする。
  Widget _front(HomeSummary s, double height) {
    final guest = _loaded && !s.loggedIn;
    final short =
        height < (guest ? _guestFixedHeight : _fixedHeight) + _minRing;
    final ring = Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: HomeIconRing(
        clock: _time,
        onOpen: _open,
        reduceMotion: _reduceMotion,
        // バトルの入口は置かないので、戦闘の途中も「冒険」の印で知らせる（冒険の画面で続きができる）
        badges: {if (s.pendingGains > 0 || s.battle) AppSection.adventure},
      ),
    );
    final column = Column(
      mainAxisSize: short ? MainAxisSize.min : MainAxisSize.max,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: HomePlayerPlate(
                summary: s,
                loaded: _loaded,
                onTap: () => _open(AppSection.status),
              ),
            ),
            if (widget.onOpenMenu != null) ...[
              const SizedBox(width: 8),
              HomeRoundButton(
                icon: Icons.menu_rounded,
                tooltip: 'メニュー',
                onTap: widget.onOpenMenu!,
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (guest) ...[
          HomeLoginCard(session: widget.session, onLoggedIn: (_) => _load()),
          const SizedBox(height: 8),
        ],
        _chips(s, guest),
        if (s.daily.isNotEmpty || s.down.isNotEmpty) ...[
          const SizedBox(height: 8),
          HomeDailyRow(summary: s),
        ],
        short
            ? SizedBox(height: _shortRing, child: ring)
            : Expanded(child: ring),
      ],
    );
    return short ? SingleChildScrollView(child: column) : column;
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary;
    final garden = Image.asset(
      HomePage.garden,
      fit: BoxFit.cover,
      alignment: const Alignment(.54, -.06),
      excludeFromSemantics: true,
    );
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.cream,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth, h = constraints.maxHeight;
          if (w <= 0 || h <= 0) return const SizedBox.shrink();
          return Stack(
            fit: StackFit.expand,
            children: [
              // 庭：ごくゆっくり揺れる
              ValueListenableBuilder<double>(
                valueListenable: _time,
                child: RepaintBoundary(
                  child: AppSkins.palette.monochrome
                      ? ColorFiltered(colorFilter: _sepia, child: garden)
                      : garden,
                ),
                builder: (_, t, art) => Transform.translate(
                  offset: Offset(
                    w * .01 * math.sin(t * .31),
                    h * .005 * math.cos(t * .27),
                  ),
                  child: Transform.scale(
                    scale: 1.05 + .01 * math.sin(t * .23),
                    child: art,
                  ),
                ),
              ),
              // 紙の色の幕：庭を淡くして、魔法陣と入口を引き立てる（まん中は明るく、上下は濃く）
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      radius: .85,
                      colors: [
                        AppColors.cream.withValues(alpha: .8),
                        AppColors.cream.withValues(alpha: .28),
                      ],
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.petal.withValues(alpha: .82),
                        AppColors.petal.withValues(alpha: 0),
                        AppColors.petal.withValues(alpha: 0),
                        AppColors.petal.withValues(alpha: .78),
                      ],
                      stops: const [0, .26, .74, 1],
                    ),
                  ),
                ),
              ),
              IgnorePointer(
                child: CustomPaint(
                  painter: HomeSparkles(_time, color: AppColors.gilt),
                ),
              ),
              IgnorePointer(
                child: CustomPaint(
                  painter: HomePetals(
                    _time,
                    light: AppColors.blush,
                    deep: AppColors.raspberryLight,
                  ),
                ),
              ),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      child: LayoutBuilder(
                        builder: (context, box) => _front(s, box.maxHeight),
                      ),
                    ),
                  ),
                ),
              ),
              // 表示のときは白からふわっと現れる
              IgnorePointer(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 1, end: 0),
                  duration: const Duration(milliseconds: 420),
                  curve: Curves.easeOut,
                  builder: (_, v, _) => v == 0
                      ? const SizedBox.shrink()
                      : ColoredBox(color: Colors.white.withValues(alpha: v)),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
