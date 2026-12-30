import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/activity_state.dart';
import '../../models/home_summary.dart';
import '../../navigation/app_section.dart';
import '../../theme/app_theme.dart';
import '../../session/app_session.dart';
import '../character/character_icon.dart';
import '../character/character_login_form.dart';
import 'home_effects.dart';

/// 押すと少し縮む、ホームの入口。読み上げには [label] を出す。
class HomePressable extends StatefulWidget {
  const HomePressable({
    super.key,
    required this.label,
    required this.onTap,
    required this.child,
  });

  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  State<HomePressable> createState() => _HomePressableState();
}

class _HomePressableState extends State<HomePressable> {
  bool _down = false;

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: widget.label,
    excludeSemantics: true,
    onTap: widget.onTap,
    child: MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? .93 : 1,
          duration: const Duration(milliseconds: 90),
          child: widget.child,
        ),
      ),
    ),
  );
}

/// ホームのプレイヤーの丸い顔アイコン（光る輪つき）。
class HomeAvatar extends StatelessWidget {
  const HomeAvatar({super.key, required this.name, this.url, this.size = 54});

  final String name;
  final String? url;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(2.5),
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: SweepGradient(
        colors: [
          AppColors.gilt,
          Colors.white,
          AppColors.raspberryLight,
          AppColors.gilt,
        ],
      ),
    ),
    child: CharacterAvatar(name: name, url: url, size: size),
  );
}

/// リソースの棒の色（明るい側・濃い側）。黒のスキンでは落ち着いた色にする。
(Color, Color) _gaugeColors(String label) {
  final mono = AppSkins.palette.monochrome;
  return switch (label) {
    'HP' =>
      mono
          ? (const Color(0xFFCB7A62), const Color(0xFFA8432F))
          : (const Color(0xFFFF9DB8), const Color(0xFFEE5C88)),
    'SP' =>
      mono
          ? (const Color(0xFF9DB07A), const Color(0xFF6E8B4E))
          : (const Color(0xFF9BE3BF), const Color(0xFF4FBF8D)),
    'SAN' =>
      mono
          ? (const Color(0xFFA796BC), const Color(0xFF7D6B9A))
          : (const Color(0xFFCDB6F5), const Color(0xFF9D7FE0)),
    _ =>
      mono
          ? (const Color(0xFF5E8A8F), const Color(0xFF2F5560))
          : (const Color(0xFFA5D4FA), const Color(0xFF5FA6EC)),
  };
}

/// 画面の上の、プレイヤーの札（顔アイコン・レベル・名前・リソース）。押すとステータスを開く。
class HomePlayerPlate extends StatelessWidget {
  const HomePlayerPlate({
    super.key,
    required this.summary,
    required this.loaded,
    required this.onTap,
  });

  final HomeSummary summary;

  /// 一度でも読み終えたか（読むまでは「読み込み中」を出す）。
  final bool loaded;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = summary;
    final guest = !s.loggedIn;
    final name = !loaded ? 'ようこそ' : (guest ? 'ゲスト' : s.name);
    return HomePressable(
      label: guest ? 'ログイン' : 'キャラクター記録',
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 6, 8, 6),
        decoration: glassCard(radius: 38, opacity: .84),
        child: Row(
          children: [
            HomeAvatar(
              name: guest ? '' : s.name,
              url: guest ? null : s.iconUrl,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (s.level != null) ...[
                        _LevelPill(s.level!),
                        const SizedBox(width: 6),
                      ],
                      Flexible(
                        child: Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (guest)
                    Text(
                      loaded ? 'ログインしていません' : '読み込み中…',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.inkSoft,
                      ),
                    )
                  else if (s.gauges.isNotEmpty)
                    _GaugeGrid(s.gauges),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.inkSoft,
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelPill extends StatelessWidget {
  const _LevelPill(this.level);

  final int level;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1.5),
    decoration: BoxDecoration(
      gradient: AppColors.gradient,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      'Lv $level',
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppColors.onAccent,
      ),
    ),
  );
}

/// リソースを2列に並べる（HP・SP ／ SAN・MP）。
class _GaugeGrid extends StatelessWidget {
  const _GaugeGrid(this.gauges);

  final List<HomeGauge> gauges;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 0; i < gauges.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 3),
        Row(
          children: [
            Expanded(child: _Gauge(gauges[i])),
            const SizedBox(width: 10),
            Expanded(
              child: i + 1 < gauges.length
                  ? _Gauge(gauges[i + 1])
                  : const SizedBox.shrink(),
            ),
          ],
        ),
      ],
    ],
  );
}

class _Gauge extends StatelessWidget {
  const _Gauge(this.gauge);

  final HomeGauge gauge;

  @override
  Widget build(BuildContext context) {
    final (light, deep) = _gaugeColors(gauge.label);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Text(
              gauge.label,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: deep,
              ),
            ),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                '${gauge.now}/${gauge.max}',
                maxLines: 1,
                overflow: TextOverflow.clip,
                softWrap: false,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 9.5,
                  height: 1.2,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 1.5),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(color: AppColors.blush.withValues(alpha: .75)),
                FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: gauge.rate,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [light, deep]),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// 白い丸ボタン（メニュー）。
class HomeRoundButton extends StatelessWidget {
  const HomeRoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: HomePressable(
      label: tooltip,
      onTap: onTap,
      child: Container(
        width: 46,
        height: 46,
        decoration: glassButton(radius: 23),
        child: Icon(icon, color: AppColors.raspberry),
      ),
    ),
  );
}

/// 細長い札（現在地・精霊石・所持金・キャラクター作成）。[strong] は苺色に塗る。
class HomeChip extends StatelessWidget {
  const HomeChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.chevron = false,
    this.strong = false,
    this.semanticLabel,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  /// 右に「開く」の矢印を出すか。
  final bool chevron;
  final bool strong;

  /// 読み上げの名前（数だけの札に、何の数かを足す）。無ければ [label]。
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ink = strong ? AppColors.onAccent : AppColors.ink;
    return HomePressable(
      label: semanticLabel ?? label,
      onTap: onTap,
      child: Container(
        height: 34,
        padding: EdgeInsets.fromLTRB(10, 0, chevron ? 6 : 13, 0),
        decoration: strong
            ? BoxDecoration(
                gradient: AppColors.gradient,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: Colors.white, width: 1.5),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.raspberry.withValues(alpha: .3),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              )
            : glassCard(radius: 17, opacity: .84),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 17,
              color: strong
                  ? AppColors.onAccent
                  : iconColor ?? AppColors.raspberry,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: ink,
                ),
              ),
            ),
            if (chevron)
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: AppColors.inkSoft,
              ),
          ],
        ),
      ),
    );
  }
}

/// 今日の残り回数（宿・クエスト・採取）と、行動不能の札を横に並べる（入りきらなければ折り返す）。見出しは付けない。
class HomeDailyRow extends StatelessWidget {
  const HomeDailyRow({super.key, required this.state, this.onTap});

  final ActivityState state;

  /// 押すと活動の画面を開く。
  final VoidCallback? onTap;

  static IconData _icon(String label) => switch (label) {
    '宿' => Icons.hotel_rounded,
    'クエスト' => Icons.assignment_rounded,
    _ => Icons.spa_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final s = state;
    final row = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final d in s.counts)
              _DailyChip(
                icon: _icon(d.label),
                label: d.label,
                value: '${d.left}/${d.limit}',
                color: d.left > 0 ? AppColors.raspberry : AppColors.inkSoft,
                done: d.left <= 0,
              ),
            if (s.down.isNotEmpty)
              _DailyChip(
                icon: Icons.bedtime_rounded,
                label: '行動不能',
                value: s.down,
                color: AppColors.danger,
              ),
          ],
        ),
      ],
    );
    final tap = onTap;
    return tap == null
        ? row
        : HomePressable(label: '活動', onTap: tap, child: row);
  }
}

class _DailyChip extends StatelessWidget {
  const _DailyChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
    this.done = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  /// 今日の分を使い切ったか（淡く出す）。
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
    decoration: glassCard(radius: 17, opacity: done ? .62 : .84),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color.withValues(alpha: done ? .5 : 1),
          ),
          child: Icon(icon, size: 14, color: Colors.white),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.ink,
          ),
        ),
        const SizedBox(width: 7),
        Text(
          value,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    ),
  );
}

/// 飾りつきの入口（レースの縁の宝石にアイコン、下に名前の札）。
class HomeMedal extends StatelessWidget {
  const HomeMedal({
    super.key,
    required this.section,
    required this.size,
    required this.onTap,
    this.badge = false,
  });

  final AppSection section;

  /// 宝石の台座の直径。
  final double size;
  final VoidCallback onTap;

  /// 「見てほしいものがある」印を出すか。
  final bool badge;

  @override
  Widget build(BuildContext context) {
    // どの入口も、スキンのボタンの色（苺色）にそろえる
    final light = AppColors.raspberryLight, deep = AppColors.raspberry;
    return HomePressable(
      label: section.label,
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Stack(
              clipBehavior: Clip.none,
              fit: StackFit.expand,
              children: [
                RepaintBoundary(
                  child: CustomPaint(
                    painter: HomeMedalFace(
                      light: light,
                      deep: deep,
                      rim: AppColors.gilt,
                      paper: AppColors.cream,
                    ),
                  ),
                ),
                Icon(
                  section.icon,
                  size: size * .4,
                  color: AppColors.onAccent,
                  shadows: [
                    Shadow(
                      color: deep,
                      blurRadius: size * .08,
                      offset: Offset(0, size * .02),
                    ),
                  ],
                ),
                if (badge)
                  Positioned(
                    right: size * .06,
                    top: size * .06,
                    child: const _Badge(),
                  ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.cream.withValues(alpha: .86),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: Colors.white),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                section.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// ホームの薄い魔法陣。ごくゆっくり回る。登場の演出では、透明なところから、回りながら現れる。
class HomeEmblem extends StatelessWidget {
  const HomeEmblem({
    super.key,
    required this.clock,
    this.intro = kAlwaysCompleteAnimation,
  });

  /// 演出の時計（秒）。
  final ValueListenable<double> clock;

  /// 登場の演出の進み（0 から 1）。
  final Animation<double> intro;

  /// 登場の演出のうち、[begin] から [end] の区間の進み（0 から 1）。
  double _part(double begin, double end, [Curve curve = Curves.easeOutCubic]) =>
      Interval(begin, end, curve: curve).transform(intro.value);

  @override
  Widget build(BuildContext context) {
    final art = Image.asset(
      HomeIconRing.emblem,
      fit: BoxFit.fill,
      excludeFromSemantics: true,
    );
    return AnimatedBuilder(
      animation: intro,
      child: ValueListenableBuilder<double>(
        valueListenable: clock,
        child: RepaintBoundary(
          child: AppSkins.palette.monochrome
              ? ColorFiltered(colorFilter: HomeIconRing.sepia, child: art)
              : art,
        ),
        builder: (_, t, art) => Transform.rotate(angle: t * .02, child: art),
      ),
      // 登場の演出：透明なところから、ゆっくり回りながら現れる（大きさは変えない）
      builder: (_, art) => Opacity(
        opacity:
            HomeIconRing.emblemOpacity * _part(.04, .8, Curves.easeInOutSine),
        child: Transform.rotate(
          angle: -HomeIconRing.introTurn * (1 - _part(.04, 1)),
          child: art,
        ),
      ),
    );
  }
}

/// 画面のまん中の、薄い魔法陣と、輪に並べた各画面の入口。
class HomeIconRing extends StatelessWidget {
  const HomeIconRing({
    super.key,
    required this.clock,
    required this.onOpen,
    this.badges = const {},
    this.intro = kAlwaysCompleteAnimation,
    this.unfold = kAlwaysCompleteAnimation,
    this.front = kAlwaysCompleteAnimation,
    this.emblemKey,
  });

  /// 輪に並べる画面。上から時計回り。
  static const sections = [
    AppSection.adventure,
    AppSection.farm,
    AppSection.areaMap,
    AppSection.chat,
    AppSection.search,
    AppSection.status,
    AppSection.activity,
  ];

  static const emblem = 'assets/images/title_emblem.webp';

  /// 使える幅に対する、輪の大きさと魔法陣の大きさ。
  static const double ringScale = .9;

  /// 登場の演出で、魔法陣が回る角度（ラジアン）。演出の時間いっぱいを使って、だんだんゆっくりになって止まる。
  static const double introTurn = 2.0;
  static const double emblemScale = 1.5;

  /// 入口の展開が、この進みまで来たら押せるようにする（入口どうしが重ならなくなる所）。
  static const double tappableFrom = .7;

  /// 魔法陣の濃さ。タイトルの画面（0.42）より薄くする。
  static const double emblemOpacity = .24;

  /// セピア色（黒のスキンで、魔法陣の色を抜く）。透明なところはそのまま。
  static const sepia = ColorFilter.matrix(<double>[
    .393, .769, .189, 0, 0, //
    .349, .686, .168, 0, 0, //
    .272, .534, .131, 0, 0, //
    0, 0, 0, 1, 0, //
  ]);

  /// 演出の時計（秒）。魔法陣と目盛りを回し、入口を小さく浮き沈みさせる。
  final ValueListenable<double> clock;
  final ValueChanged<AppSection> onOpen;

  /// 印を出す画面。
  final Set<AppSection> badges;

  /// 登場の演出の進み（0 から 1）。魔法陣が光とともに回りながら広がり、入口が上から順に現れる。
  final Animation<double> intro;

  /// 入口の展開の進み（0 から 1）。0 のあいだ（ログインするまで）は入口を出さず、
  /// 0 から 1 へ進むと、上の入口から時計回りに回って輪に広がる。
  final Animation<double> unfold;

  /// 入口と輪の線の濃さ（魔法陣には掛けない）。
  final Animation<double> front;

  /// 魔法陣の場所を外から読むための鍵。
  final Key? emblemKey;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = math.min(math.min(box.maxWidth, box.maxHeight), 520.0);
      if (side <= 0) return const SizedBox.shrink();
      final medal = (side * .18).clamp(42.0, 76.0);
      // 入口1つの大きさ（宝石と、その下の名前の札）
      final itemW = medal + 18, itemH = medal + 18;
      // 輪は使える幅より小さくし、魔法陣は輪より大きく出す
      final radius = (side * ringScale - itemW) / 2;
      // 輪の中心。宝石の中心が円に並ぶようにし、名前の札は下にはみ出す分だけ、中心を上へ寄せる
      final cx = side / 2, cy = side / 2 - 9;
      final emblemSide = side * emblemScale;
      return Center(
        child: SizedBox(
          width: side,
          height: side,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // 魔法陣：ごくゆっくり回る
              Positioned(
                left: cx - emblemSide / 2,
                top: cy - emblemSide / 2,
                width: emblemSide,
                height: emblemSide,
                child: IgnorePointer(
                  key: emblemKey,
                  child: HomeEmblem(clock: clock, intro: intro),
                ),
              ),
              // 入口と輪の線（ホームから離れるときは、魔法陣を残して、これだけを消していく）
              Positioned.fill(
                child: FadeTransition(
                  opacity: front,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // 登場の演出：魔法陣の中心から広がる光の輪
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: HomeIntroBurst(
                              intro,
                              center: Offset(cx, cy),
                              reach: emblemSide / 2,
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        left: cx - radius,
                        top: cy - radius,
                        width: radius * 2,
                        height: radius * 2,
                        child: IgnorePointer(
                          child: FadeTransition(
                            // 輪の線は、入口の展開とともに現れる
                            opacity: CurvedAnimation(
                              parent: unfold,
                              curve: const Interval(0, .6),
                            ),
                            child: CustomPaint(
                              painter: HomeRingLines(
                                clock,
                                radius: radius,
                                gap: medal * .74,
                                count: sections.length,
                                color: AppColors.gilt,
                              ),
                            ),
                          ),
                        ),
                      ),
                      for (final (i, section) in sections.indexed)
                        _unfolding(
                          i,
                          cx: cx,
                          cy: cy,
                          radius: radius,
                          itemW: itemW,
                          itemH: itemH,
                          medal: medal,
                          child: ValueListenableBuilder<double>(
                            valueListenable: clock,
                            child: HomeMedal(
                              section: section,
                              size: medal,
                              badge: badges.contains(section),
                              onTap: () => onOpen(section),
                            ),
                            builder: (_, t, child) => Transform.translate(
                              offset: Offset(
                                0,
                                2.2 * math.sin(t * 1.15 + i * .9),
                              ),
                              child: child,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  /// 入口の展開：はじめは全部が上の入口の場所に重なっていて、時計回りに回りながら、それぞれの場所へ広がる。
  /// 展開の前（ログインするまで）は、入口を出さない（押せない）。
  Widget _unfolding(
    int i, {
    required double cx,
    required double cy,
    required double radius,
    required double itemW,
    required double itemH,
    required double medal,
    required Widget child,
  }) => AnimatedBuilder(
    animation: unfold,
    child: child,
    builder: (_, child) {
      final u = unfold.value;
      if (u <= 0) return const SizedBox.shrink();
      final spread = Curves.easeInOutCubic.transform(u);
      final angle = -math.pi / 2 + spread * i * 2 * math.pi / sections.length;
      final r = radius * (.55 + .45 * Curves.easeOutBack.transform(u));
      final show = Interval(0, .35).transform(u);
      return Positioned(
        left: cx + r * math.cos(angle) - itemW / 2,
        top: cy + r * math.sin(angle) - medal / 2,
        width: itemW,
        height: itemH,
        // 重なっているあいだだけ押せなくする。広がり終わる前でも、離れて見えたら押せる。
        // 押せるようになってからは包み方を変えない（変えると、押している途中の指が外れる）
        child: IgnorePointer(
          ignoring: u < tappableFrom,
          child: show >= 1
              ? child
              : Opacity(
                  opacity: show,
                  child: Transform.scale(scale: .5 + .5 * show, child: child),
                ),
        ),
      );
    },
  );
}

/// ログインしていないときの、ログインの欄。
class HomeLoginCard extends StatelessWidget {
  const HomeLoginCard({
    super.key,
    required this.session,
    required this.onLoggedIn,
  });

  final AppSession session;
  final ValueChanged<String> onLoggedIn;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    decoration: glassCard(radius: 22, opacity: .9),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.login_rounded, size: 18, color: AppColors.raspberry),
            const SizedBox(width: 6),
            Text(
              'ログイン',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.raspberry,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        CharacterLoginForm(session: session, onLoggedIn: onLoggedIn),
      ],
    ),
  );
}

/// 「見てほしいものがある」印の小さな丸。
class _Badge extends StatelessWidget {
  const _Badge();

  @override
  Widget build(BuildContext context) => Container(
    width: 12,
    height: 12,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: const Color(0xFFFF5470),
      border: Border.all(color: Colors.white, width: 2),
    ),
  );
}
