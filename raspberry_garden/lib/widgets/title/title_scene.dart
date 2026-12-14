import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'title_effects.dart';

/// タイトルの絵を奥から順に重ねる。画面遷移の白フェードは SplashPage が担当する。
class TitleScene extends StatefulWidget {
  const TitleScene({super.key});

  static const garden = 'assets/images/title_garden.webp';
  static const emblem = 'assets/images/title_emblem.webp';
  static const utarea = 'assets/images/title_utarea.webp';
  static const logo = 'assets/images/title_logo.webp';
  static const artwork = [garden, emblem, utarea, logo];

  @override
  State<TitleScene> createState() => _TitleSceneState();
}

class _TitleSceneState extends State<TitleScene> with SingleTickerProviderStateMixin {
  /// 絵の読み込みと最初の描画が落ち着いてから登場が始まるよう、時計は少し手前から進める。
  static const _lead = -.3;

  /// 全ての層が登場し終えた時刻（動きを減らす設定ではここで止める）。
  static const _settled = 4.5;

  /// ウタレアは庭と紋章が透けて見える濃さにする。
  static const _figureOpacity = .52;

  final _time = ValueNotifier<double>(_lead);
  late final Ticker _ticker;
  double _start = _lead;
  bool _ready = false;
  bool _reduceMotion = false;

  // ウタレアの絵の縁のぼかしは一度だけ焼き込む（毎フレームのマスク合成をなくす）。
  ui.Image? _figureSource;
  final _figures = <bool, ui.Image>{};
  ImageStream? _figureStream;
  late final _figureListener = ImageStreamListener((info, _) {
    _figureSource?.dispose();
    _figureSource = info.image.clone();
    info.dispose();
    for (final image in _figures.values) {
      image.dispose();
    }
    _figures.clear();
    if (mounted) setState(() {});
  });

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
      // 本編の背景も先に読んでおく（タップ後の切り替えで待たせない）。
      if (mounted) precacheImage(const AssetImage('assets/images/main.webp'), context).ignore();
      if (!mounted) return;
      _figureStream = const AssetImage(TitleScene.utarea).resolve(createLocalImageConfiguration(context))
        ..addListener(_figureListener);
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
      _time.value = _settled;
    } else if (_ready && !_ticker.isActive) {
      _start = _time.value;
      _ticker.start();
    }
  }

  @override
  void dispose() {
    _figureStream?.removeListener(_figureListener);
    _figureSource?.dispose();
    for (final image in _figures.values) {
      image.dispose();
    }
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
          final logoW = wide ? math.min(sw * .48, sh * 1.06) : math.min(sw * .84, sh * .58);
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
                    scale: 1.045 + .07 * (1 - reveal(t, 0, 4.2)) + .012 * math.sin(t * .277),
                    child: art,
                  ),
                ),
              ),
              CustomPaint(painter: MorningLight(_time, sealCenter, sealD, logoCenter, logoW)),
              Positioned.fromRect(
                rect: Rect.fromCenter(center: sealCenter, width: sealD, height: sealD),
                child: ValueListenableBuilder<double>(
                  valueListenable: _time,
                  builder: (_, t, _) {
                    final enter = reveal(t, .3, 2.3);
                    // 透明度は絵に直接かける（重ね描き用の層を作らない）。
                    return Transform.rotate(
                      angle: t * .055 - (1 - enter) * .32,
                      child: Transform.scale(
                        scale: .86 + .14 * enter,
                        child: Image.asset(
                          TitleScene.emblem,
                          fit: BoxFit.fill,
                          excludeFromSemantics: true,
                          opacity: AlwaysStoppedAnimation(enter * (.39 + .04 * math.sin(t * .7))),
                        ),
                      ),
                    );
                  },
                ),
              ),
              CustomPaint(painter: AstralRing(_time, sealCenter, sealD)),
              Positioned(
                right: -figureW * .023,
                bottom: -figureW * .047,
                width: figureW,
                height: figureW * 1400 / 1179,
                child: _figureLayer(figureW, featherLeft: figureW * .97 < w),
              ),
              CustomPaint(painter: GardenBreeze(_time)),
              Positioned.fromRect(
                rect: Rect.fromCenter(center: logoCenter, width: logoW, height: logoW * 482 / 1179),
                child: _animate(_art(TitleScene.logo), (t, art) {
                  final enter = reveal(t, 1.5, 2.9);
                  return Opacity(
                    opacity: enter,
                    child: Transform.translate(
                      offset: Offset(0, logoW * (.004 * math.sin(t * .9) - .035 * (1 - enter))),
                      child: Transform.scale(
                        scale: .96 + .04 * enter,
                        // 最初の光は、ロゴが出そろった直後に一度流す。
                        child: _shine(art, (t - 3.0) % 6.6 / 1.7),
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
                    final enter = reveal(t, 2.3, 3.1);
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

  /// ウタレア。下からゆっくり現れ、その後は小さく揺れる。
  Widget _figureLayer(double figureW, {required bool featherLeft}) {
    final baked = _bakedFigure(featherLeft);
    final fallback = baked == null ? RepaintBoundary(child: _figure(featherLeft: featherLeft)) : null;
    return ValueListenableBuilder<double>(
      valueListenable: _time,
      builder: (_, t, _) {
        final enter = reveal(t, .8, 2.8);
        return Transform.translate(
          offset: Offset(
            figureW * (.018 * (1 - enter) + .006 * math.sin(t * .62)),
            figureW * (.07 * (1 - enter) + .008 * math.cos(t * .8)),
          ),
          child: baked != null
              ? RawImage(
                  image: baked,
                  fit: BoxFit.fill,
                  opacity: AlwaysStoppedAnimation(_figureOpacity * enter),
                )
              : Opacity(opacity: _figureOpacity * enter, child: fallback),
        );
      },
    );
  }

  /// 縁をぼかした絵を一度だけ作る。元の絵をまだ読めていなければ null。
  ui.Image? _bakedFigure(bool featherLeft) {
    final source = _figureSource;
    if (source == null) return null;
    return _figures.putIfAbsent(featherLeft, () {
      final bounds = Rect.fromLTWH(0, 0, source.width.toDouble(), source.height.toDouble());
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, bounds);
      canvas.saveLayer(bounds, Paint());
      canvas.drawImage(source, Offset.zero, Paint()..filterQuality = FilterQuality.medium);
      final mask = Paint()..blendMode = BlendMode.dstIn;
      canvas.drawRect(
        bounds,
        mask
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Colors.white],
            stops: [.058, .124],
          ).createShader(bounds),
      );
      if (featherLeft) {
        canvas.drawRect(
          bounds,
          mask
            ..shader = const LinearGradient(
              colors: [Colors.transparent, Colors.white],
              stops: [0, .245],
            ).createShader(bounds),
        );
      }
      canvas.restore();
      final picture = recorder.endRecording();
      final image = picture.toImageSync(source.width, source.height);
      picture.dispose();
      return image;
    });
  }

  // 原画の上端と、横画面で見える左端を庭の光になじませる（焼き込んだ絵ができるまでの表示）。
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
