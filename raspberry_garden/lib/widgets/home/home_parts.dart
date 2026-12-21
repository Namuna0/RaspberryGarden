import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../models/home_summary.dart';
import '../../navigation/app_section.dart';
import '../../theme/app_theme.dart';
import '../character/character_icon.dart';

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
      label: guest ? 'ログイン' : 'ステータス',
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
                      loaded ? 'タップしてログイン' : '読み込み中…',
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

/// 細長い札（現在地・所持金・キャラクター作成）。[strong] は苺色に塗る。
class HomeChip extends StatelessWidget {
  const HomeChip({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.iconColor,
    this.chevron = false,
    this.strong = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? iconColor;

  /// 右に「開く」の矢印を出すか。
  final bool chevron;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    final ink = strong ? AppColors.onAccent : AppColors.ink;
    return HomePressable(
      label: label,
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

/// 今日の残り回数（宿・クエスト・採取）と、行動不能の札を縦に並べる。
class HomeDailyColumn extends StatelessWidget {
  const HomeDailyColumn({super.key, required this.summary});

  final HomeSummary summary;

  static IconData _icon(String label) => switch (label) {
    '宿' => Icons.hotel_rounded,
    'クエスト' => Icons.assignment_rounded,
    _ => Icons.spa_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final s = summary;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (s.down.isNotEmpty) ...[
          _DailyChip(
            icon: Icons.bedtime_rounded,
            label: '行動不能',
            value: s.down,
            color: AppColors.danger,
          ),
          const SizedBox(height: 6),
        ],
        if (s.daily.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.ink.withValues(alpha: .58),
              borderRadius: BorderRadius.circular(9),
            ),
            child: const Text(
              'きょうの残り',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: .5,
              ),
            ),
          ),
          const SizedBox(height: 6),
        ],
        for (final d in s.daily) ...[
          _DailyChip(
            icon: _icon(d.label),
            label: d.label,
            value: '${d.left}/${d.limit}',
            color: d.left > 0 ? AppColors.raspberry : AppColors.inkSoft,
            done: d.left <= 0,
          ),
          const SizedBox(height: 6),
        ],
      ],
    );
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

/// 右に並ぶ丸い近道（アイコンの下に小さな名前）。
class HomeShortcut extends StatelessWidget {
  const HomeShortcut({super.key, required this.section, required this.onTap});

  final AppSection section;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => HomePressable(
    label: section.label,
    onTap: onTap,
    child: SizedBox(
      width: 60,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: glassButton(radius: 23),
            child: Icon(section.icon, size: 22, color: AppColors.raspberry),
          ),
          const SizedBox(height: 3),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
            decoration: BoxDecoration(
              color: AppColors.cream.withValues(alpha: .78),
              borderRadius: BorderRadius.circular(8),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                section.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// ウタレアのひとことの吹き出し。押すと次のひとこと。
class HomeSpeechBubble extends StatelessWidget {
  const HomeSpeechBubble({
    super.key,
    required this.speaker,
    required this.line,
    required this.onTap,
  });

  final String speaker;
  final String line;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '$speaker：$line',
    excludeSemantics: true,
    onTap: onTap,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 11),
            padding: const EdgeInsets.fromLTRB(16, 19, 26, 12),
            decoration: glassCard(radius: 22, opacity: .9),
            constraints: const BoxConstraints(minHeight: 66),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 240),
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.centerLeft,
                children: [...previous, ?current],
              ),
              child: SizedBox(
                key: ValueKey(line),
                width: double.infinity,
                child: Text(
                  line,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.5,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            top: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 2.5,
              ),
              decoration: BoxDecoration(
                gradient: AppColors.gradient,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                speaker,
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onAccent,
                  letterSpacing: 1,
                ),
              ),
            ),
          ),
          Positioned(
            right: 8,
            bottom: 4,
            child: Icon(
              Icons.arrow_drop_down_rounded,
              size: 22,
              color: AppColors.raspberryLight,
            ),
          ),
        ],
      ),
    ),
  );
}

/// 画面の下の入口。左右に2つずつ、まん中に大きな「冒険」。
class HomeDock extends StatelessWidget {
  const HomeDock({
    super.key,
    required this.clock,
    required this.onOpen,
    this.adventureBadge = false,
    this.battleBadge = false,
  });

  /// 演出の時計（秒）。「冒険」の光の輪を回す。
  final ValueListenable<double> clock;
  final ValueChanged<AppSection> onOpen;

  /// 記録待ちの入手があるとき、「冒険」に印を出す。
  final bool adventureBadge;

  /// 戦闘の途中のとき、「バトル」に印を出す。
  final bool battleBadge;

  static const double _center = 84;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 90,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 64,
          child: DecoratedBox(
            decoration: glassCard(radius: 26, opacity: .88),
            child: Row(
              children: [
                _DockItem(AppSection.status, onOpen),
                _DockItem(AppSection.equipment, onOpen),
                const SizedBox(width: _center + 4),
                _DockItem(AppSection.inventory, onOpen),
                _DockItem(AppSection.battle, onOpen, badge: battleBadge),
              ],
            ),
          ),
        ),
        Align(
          alignment: Alignment.topCenter,
          child: HomePressable(
            label: AppSection.adventure.label,
            onTap: () => onOpen(AppSection.adventure),
            child: SizedBox(
              width: _center,
              height: _center,
              child: Stack(
                clipBehavior: Clip.none,
                fit: StackFit.expand,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: clock,
                    child: Container(
                      margin: const EdgeInsets.all(3.5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: AppColors.gradient,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            AppSection.adventure.icon,
                            size: 32,
                            color: AppColors.onAccent,
                          ),
                          Text(
                            AppSection.adventure.label,
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.2,
                              fontWeight: FontWeight.w700,
                              color: AppColors.onAccent,
                              letterSpacing: 2,
                            ),
                          ),
                        ],
                      ),
                    ),
                    builder: (_, t, face) => DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: SweepGradient(
                          transform: GradientRotation(t * .9),
                          colors: [
                            Colors.white,
                            AppColors.gilt,
                            Colors.white,
                            AppColors.raspberryLight,
                            Colors.white,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.raspberry.withValues(
                              alpha: .3 + .12 * math.sin(t * 2.1),
                            ),
                            blurRadius: 16 + 5 * math.sin(t * 2.1),
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: face,
                    ),
                  ),
                  if (adventureBadge)
                    const Positioned(right: 8, top: 6, child: _Badge()),
                ],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _DockItem extends StatelessWidget {
  const _DockItem(this.section, this.onOpen, {this.badge = false});

  final AppSection section;
  final ValueChanged<AppSection> onOpen;
  final bool badge;

  @override
  Widget build(BuildContext context) => Expanded(
    child: HomePressable(
      label: section.label,
      onTap: () => onOpen(section),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(section.icon, size: 25, color: AppColors.raspberry),
              if (badge) const Positioned(right: -5, top: -3, child: _Badge()),
            ],
          ),
          const SizedBox(height: 2),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                section.label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.ink,
                ),
              ),
            ),
          ),
        ],
      ),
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
