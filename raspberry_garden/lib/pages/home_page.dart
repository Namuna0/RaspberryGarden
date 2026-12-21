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

/// ホームの画面。庭の絵とウタレアを背に、キャラクターの今の様子（名前・レベル・リソース・所持金・現在地・今日の残り回数）と、
/// 各画面への入口を並べる。ここからは何も書き換えない（読むだけ）。
class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.session,
    required this.onOpen,
    this.active = false,
    this.onOpenMenu,
    this.clock = DateTime.now,
  });

  final AppSession session;

  /// 入口を押したとき、その画面を開く。
  final ValueChanged<AppSection> onOpen;

  /// 今この画面が表示されているか。表示になったとき読み直し、隠れているあいだは演出を止める。
  final bool active;
  final VoidCallback? onOpenMenu;

  /// 今の時刻（あいさつを決める）。
  final DateTime Function() clock;

  static const garden = 'assets/images/title_garden.webp';
  static const figure = 'assets/images/title_utarea.webp';

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  /// セピア色（黒のスキンで、庭とウタレアの色を抜く）。透明なところはそのまま。
  static const _sepia = ColorFilter.matrix(<double>[
    .393, .769, .189, 0, 0, //
    .349, .686, .168, 0, 0, //
    .272, .534, .131, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  /// 使える高さがこれより低いときは、まん中の段を [_shortMiddle] の高さにして、全体を縦に動かせるようにする。
  static const double _shortHeight = 470;
  static const double _shortMiddle = 150;

  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker;
  double _start = 0;
  bool _reduceMotion = false;

  HomeSummary _summary = const HomeSummary();
  bool _loaded = false;
  bool _loading = false;
  bool _failed = false;

  /// 今出しているひとことの番号（押すたびに次へ）。
  int _line = 0;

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

  /// キャラクターの今の様子を読む。ログインしていなければ、ゲストの表示にする。
  /// 文章の1つが読めなくても、ほかは出す（読めなかった欄は出さない）。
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
      Future<String> text(String path) async {
        try {
          return (await session.character.text(path: path, me: me)).text;
        } catch (e) {
          debugPrint('home read error ($path): $e');
          return '';
        }
      }

      Future<AdventureStatus?> adventure() async {
        try {
          return await session.adventure.status(me: me);
        } catch (e) {
          debugPrint('home adventure error: $e');
          return null;
        }
      }

      final placeLoad = adventure();
      final texts = await Future.wait([
        text('/api/character/status'),
        text('/api/character/resources'),
        text('/api/character/inventory'),
        text('/api/character/appstate'),
      ]);
      final place = await placeLoad;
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
    _line = 0;
  }

  List<String> get _lines => _loaded
      ? homeLines(_summary, widget.clock())
      : [homeGreeting('', widget.clock())];

  void _nextLine() => setState(() => _line++);

  void _open(AppSection section) => widget.onOpen(section);

  Widget _skinArt(Widget child) => AppSkins.palette.monochrome
      ? ColorFiltered(colorFilter: _sepia, child: child)
      : child;

  /// 入口と札の層。[height] は使える高さ。足りない（横向きの電話など）ときは、まん中を決まった高さにして縦に動かせるようにする。
  Widget _front(HomeSummary s, List<String> lines, double height) {
    final short = height < _shortHeight;
    final middle = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(child: HomeDailyColumn(summary: s)),
        const SizedBox(width: 8),
        // 右の近道：高さが足りない画面では、左へ2列目を作る
        Expanded(
          child: Align(
            alignment: Alignment.topRight,
            child: Wrap(
              direction: Axis.vertical,
              textDirection: TextDirection.rtl,
              spacing: 8,
              runSpacing: 2,
              children: [
                for (final section in const [
                  AppSection.chat,
                  AppSection.search,
                  AppSection.areaMap,
                  AppSection.rules,
                ])
                  HomeShortcut(section: section, onTap: () => _open(section)),
              ],
            ),
          ),
        ),
      ],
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
        Row(
          children: [
            // 左の札は、所持金の札を除いた幅いっぱいまで使う（長いエリア名を途中で切らない）
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: _failed
                    ? HomeChip(
                        icon: Icons.refresh_rounded,
                        label: '読み込めませんでした（押して読み直す）',
                        onTap: _load,
                      )
                    : _loaded && !s.loggedIn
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
            if (s.coins.isNotEmpty) ...[
              const SizedBox(width: 8),
              HomeChip(
                icon: Icons.paid_rounded,
                iconColor: const Color(0xFFE9A93C),
                label: s.coins,
                onTap: () => _open(AppSection.inventory),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),
        short
            ? SizedBox(height: _shortMiddle, child: middle)
            : Expanded(child: middle),
        HomeSpeechBubble(
          speaker: 'ウタレア',
          line: lines[_line % lines.length],
          onTap: _nextLine,
        ),
        const SizedBox(height: 12),
        HomeDock(
          clock: _time,
          adventureBadge: s.pendingGains > 0,
          battleBadge: s.battle,
          onOpen: _open,
        ),
      ],
    );
    return short ? SingleChildScrollView(child: column) : column;
  }

  @override
  Widget build(BuildContext context) {
    final s = _summary;
    final lines = _lines;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: AppColors.cream,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth, h = constraints.maxHeight;
          if (w <= 0 || h <= 0) return const SizedBox.shrink();
          final wide = w / h >= .87;
          // 横の画面では頭が切れないよう高さに合わせ、縦の画面では幅いっぱいに大きく立たせる
          final figureW = wide
              ? math.min(h * .94 * 1179 / 1400, w * .62)
              : math.min(math.max(w * 1.08, h * .56), h * .72);
          final figureH = figureW * 1400 / 1179;
          // 縦の画面では右に少しはみ出させ、横の画面では中央より少し右に立たせる
          final figureLeft = wide
              // 顔（絵の左から7割ほど）が、まん中の入口の列（幅560）の右に出るように立たせる。入りきらなければ右端に寄せる
              ? math.min(w / 2 + 280 - figureW * .62, w - figureW * .96)
              : w - figureW * 1.01;
          return Stack(
            fit: StackFit.expand,
            children: [
              // 庭：ごくゆっくり揺れる
              ValueListenableBuilder<double>(
                valueListenable: _time,
                child: RepaintBoundary(
                  child: _skinArt(
                    Image.asset(
                      HomePage.garden,
                      fit: BoxFit.cover,
                      alignment: const Alignment(.54, -.06),
                      excludeFromSemantics: true,
                    ),
                  ),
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
              // 朝の光：ウタレアの後ろをやわらかく明るくする
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(wide ? .25 : .3, -.1),
                      radius: wide ? .7 : .95,
                      colors: [
                        AppColors.cream.withValues(alpha: .78),
                        AppColors.cream.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              // ウタレア：小さく浮き沈みする
              Positioned(
                left: figureLeft,
                bottom: h * (wide ? .0 : .075),
                width: figureW,
                height: figureH,
                child: IgnorePointer(
                  child: ValueListenableBuilder<double>(
                    valueListenable: _time,
                    child: RepaintBoundary(
                      child: _skinArt(
                        const FeatheredArt(
                          asset: HomePage.figure,
                          opacity: .93,
                        ),
                      ),
                    ),
                    builder: (_, t, art) => Transform.translate(
                      offset: Offset(
                        figureW * .006 * math.sin(t * .62),
                        figureW * .011 * math.cos(t * .8),
                      ),
                      child: art,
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
              // 上と下を紙の色でなじませて、文字と入口を読みやすくする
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
                        AppColors.petal.withValues(alpha: .9),
                      ],
                      stops: const [0, .24, .6, 1],
                    ),
                  ),
                ),
              ),
              // 入口の無いところ（ウタレア・庭）を押すと、次のひとこと
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _nextLine,
                  excludeFromSemantics: true,
                ),
              ),
              SafeArea(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                      child: LayoutBuilder(
                        builder: (context, box) =>
                            _front(s, lines, box.maxHeight),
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
