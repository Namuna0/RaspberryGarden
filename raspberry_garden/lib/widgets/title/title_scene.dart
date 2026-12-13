import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'title_effects.dart';

/// タイトルの絵を奥から順に重ねる。画面遷移の白フェードは SplashPage が担当する。
class TitleScene extends StatefulWidget {
  const TitleScene({super.key});

  static const garden = 'assets/images/title_garden.png';
  static const emblem = 'assets/images/title_emblem.png';
  static const utarea = 'assets/images/title_utarea.png';
  static const logo = 'assets/images/title_logo.png';
  static const artwork = [garden, emblem, utarea, logo];

  @override
  State<TitleScene> createState() => _TitleSceneState();
}

class _TitleSceneState extends State<TitleScene> with SingleTickerProviderStateMixin {
  final _time = ValueNotifier<double>(0);
  late final Ticker _ticker;
  double _start = 0;
  bool _ready = false;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker((elapsed) {
      _time.value = _start + elapsed.inMicroseconds / Duration.microsecondsPerSecond;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await Future.wait([
        for (final path in TitleScene.artwork) precacheImage(AssetImage(path), context),
      ]);
      if (!mounted) return;
      _ready = true;
      _syncClock();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncClock();
  }

  void _syncClock() {
    if (_reduceMotion) {
      _ticker.stop();
      _time.value = 3.2;
    } else if (_ready && !_ticker.isActive) {
      _start = _time.value;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  // アニメーション中も画像と文字のレイアウトを使い回す。
  Widget _animate(Widget child, Widget Function(double, Widget) transform) =>
      ValueListenableBuilder<double>(
        valueListenable: _time,
        child: RepaintBoundary(child: child),
        builder: (_, time, art) => transform(time, art!),
      );

  Widget _art(String name) => Image.asset(name, fit: BoxFit.fill, excludeFromSemantics: true);

  @override
  Widget build(BuildContext context) {
    final padding = MediaQuery.paddingOf(context);
    return ColoredBox(
      color: const Color(0xFFFFF9ED),
      child: LayoutBuilder(
        builder: (_, constraints) {
          final size = constraints.biggest;
          final w = size.width;
          final h = size.height;
          if (w <= 0 || h <= 0) return const SizedBox.shrink();
          final wide = w / h >= .87;
          final safe = padding.deflateRect(Offset.zero & size);
          if (safe.isEmpty) return const SizedBox.shrink();
          final sw = safe.width;
          final sh = safe.height;
          final logoW = wide ? math.min(sw * .48, sh * 1.06) : math.min(sw * .89, sh * .61);
          final logoCenter =
              safe.topLeft + Offset(sw * (wide ? .276 : .5), sh * (wide ? .40 : .193));
          final sealD = wide ? math.min(sh * .83, sw * .57) : math.min(w * .96, sh * .52);
          final sealCenter = wide ? Offset(w * .727, h * .468) : Offset(w / 2, h * .406);
          final figureW = wide
              ? math.min(h * .856, w * .697)
              : math.min(math.max(w * 1.042, h * .526), h * .668);
          final promptW = math.min(wide ? sw * .38 : sw * .65, 280.0);
          final promptCenter = Offset(logoCenter.dx, safe.top + sh * (wide ? .738 : .896));
          return Stack(
            fit: StackFit.expand,
            children: [
              _animate(
                Image.asset(
                  TitleScene.garden,
                  fit: BoxFit.cover,
                  alignment: const Alignment(.54, -.06),
                ),
                (t, art) => Transform.translate(
                  offset: Offset(w * .012 * math.sin(t * .34), h * .006 * math.cos(t * .29)),
                  child: Transform.scale(
                    scale: 1.045 + .096 * (1 - reveal(t, 0, 3.8)) + .012 * math.sin(t * .277),
                    child: art,
                  ),
                ),
              ),
              CustomPaint(painter: MorningLight(_time, sealCenter, sealD, logoCenter, logoW)),
              Positioned.fromRect(
                rect: Rect.fromCenter(center: sealCenter, width: sealD, height: sealD),
                child: _animate(_art(TitleScene.emblem), (t, art) {
                  final enter = reveal(t, .08, 1.9);
                  return Opacity(
                    opacity: enter * (.39 + .045 * math.sin(t * 1.1)),
                    child: Transform.rotate(
                      angle: t * .055 - (1 - enter) * .53,
                      child: Transform.scale(scale: .74 + .26 * enter, child: art),
                    ),
                  );
                }),
              ),
              CustomPaint(painter: AstralRing(_time, sealCenter, sealD)),
              Positioned(
                right: -figureW * .023,
                bottom: -figureW * .047,
                width: figureW,
                height: figureW * 1400 / 1179,
                child: _animate(_figure(featherLeft: figureW * .97 < w), (t, art) {
                  final enter = reveal(t, .26, 2.16);
                  return Transform.translate(
                    offset: Offset(
                      figureW * (.034 * (1 - enter) + .007 * math.sin(t * .76)),
                      figureW * (.111 * (1 - enter) + .009 * math.cos(t * .96)),
                    ),
                    child: Opacity(opacity: .89 * enter, child: art),
                  );
                }),
              ),
              CustomPaint(painter: GardenBreeze(_time)),
              Positioned.fromRect(
                rect: Rect.fromCenter(center: logoCenter, width: logoW, height: logoW * 482 / 1179),
                child: _animate(_art(TitleScene.logo), (t, art) {
                  final enter = reveal(t, .46, 1.76);
                  return Opacity(
                    opacity: enter,
                    child: Transform.translate(
                      offset: Offset(0, logoW * (.005 * math.sin(t * 1.16) - .06 * (1 - enter))),
                      child: Transform.scale(
                        scale: .925 + .075 * enter,
                        child: _shine(art, (t - 1.4) % 6.6 / 1.7),
                      ),
                    ),
                  );
                }),
              ),
              Positioned.fill(
                top: padding.top,
                bottom: padding.bottom,
                left: padding.left,
                right: padding.right,
                child: IgnorePointer(child: CustomPaint(painter: GardenFrame(_time))),
              ),
              Positioned.fromRect(
                rect: Rect.fromCenter(center: promptCenter, width: promptW, height: 58),
                child: _animate(
                  const Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'TAP TO START',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontFamily: 'serif',
                          fontFamilyFallback: ['Times New Roman', 'Georgia', 'ZenMaruGothic'],
                          fontSize: 15,
                          letterSpacing: 3.2,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF923351),
                        ),
                      ),
                    ),
                  ),
                  (t, label) {
                    final enter = reveal(t, 1.2, 2.12);
                    return Opacity(
                      opacity: enter,
                      child: Transform.translate(
                        offset: Offset(0, (1 - enter) * 12),
                        child: CustomPaint(
                          painter: StartRibbon(_time),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 40),
                            child: label,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // 原画の上端と、横画面で見える左端を庭の光になじませる。
  Widget _figure({required bool featherLeft}) {
    Widget image = ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) => const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.transparent, Colors.white],
        stops: [.058, .124],
      ).createShader(bounds),
      child: _art(TitleScene.utarea),
    );
    if (featherLeft) {
      image = ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => const LinearGradient(
          colors: [Colors.transparent, Colors.white],
          stops: [0, .245],
        ).createShader(bounds),
        child: image,
      );
    }
    return image;
  }

  Widget _shine(Widget art, double phase) {
    if (phase >= 1) return art;
    final x = -1.6 + 3.2 * phase;
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) => LinearGradient(
        begin: Alignment(x - .25, -.24),
        end: Alignment(x + .25, .24),
        colors: const [Color(0x00FFFCE5), Color(0xC2FFFCE5), Color(0x00FFFCE5)],
      ).createShader(bounds),
      child: art,
    );
  }
}
