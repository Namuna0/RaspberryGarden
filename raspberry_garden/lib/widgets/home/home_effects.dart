import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// ホームの画面の演出。全ての層は一つの時計（秒）を使い、描画だけを更新する。
abstract class _HomePainting extends CustomPainter {
  _HomePainting(this.clock) : super(repaint: clock);
  final ValueListenable<double> clock;
  double get time => clock.value;
}

/// ゆっくり舞い落ちる花びら。同じ花びらが画面の端で入れ替わるように、位置は経過時間から求める。
class HomePetals extends _HomePainting {
  HomePetals(super.clock, {required this.light, required this.deep});

  /// 花びらの明るい側と濃い側の色（スキンの色）。
  final Color light;
  final Color deep;

  static final _petal = Path()
    ..moveTo(0, 1)
    ..cubicTo(-.54, .46, -.96, -.77, -.25, -.98)
    ..quadraticBezierTo(-.05, -1, 0, -.7)
    ..quadraticBezierTo(.16, -1, .37, -.92)
    ..cubicTo(.92, -.57, .5, .59, 0, 1);

  late final _paint = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(-.55, -.92),
      const Offset(.3, 1),
      [Colors.white, light, deep],
      const [0, .55, 1],
    );

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, t = time;
    final k = (size.shortestSide / 390).clamp(.76, 1.45);
    for (var i = 0; i < 14; i++) {
      final f = i * .6827 % 1;
      final phase = i * 3.781;
      final fall = (i * .317 + t * (.028 + .03 * f)) % 1;
      final x0 = i * .731 + .23 * fall + .085 * math.sin(phase + fall * 8.5);
      final p = Offset(w * ((x0 % 1) * 1.24 - .12), h * (1.16 * fall - .08));
      final roll = phase + t * (.8 + .6 * f);
      final length = k * (3.5 + 6 * f + (i % 7 == 0 ? 5 : 0));
      _paint.color = Colors.black.withValues(alpha: .62);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(roll * .58 + .45 * math.sin(roll));
      canvas.scale(length * (.13 + .87 * math.cos(roll).abs()), length);
      canvas.drawPath(_petal, _paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant HomePetals old) =>
      clock != old.clock || light != old.light || deep != old.deep;
}

/// 庭にまたたく小さな光（四つの角の星）。場所は決まっていて、明るさだけがゆっくり変わる。
class HomeSparkles extends _HomePainting {
  HomeSparkles(super.clock, {required this.color});

  final Color color;

  static Path _star(double r) {
    final w = .32 * r;
    return Path()
      ..moveTo(0, -r)
      ..quadraticBezierTo(w * .2, -w * .2, r, 0)
      ..quadraticBezierTo(w * .2, w * .2, 0, r)
      ..quadraticBezierTo(-w * .2, w * .2, -r, 0)
      ..quadraticBezierTo(-w * .2, -w * .2, 0, -r);
  }

  static final _unit = _star(1);

  @override
  void paint(Canvas canvas, Size size) {
    final t = time;
    final k = (size.shortestSide / 390).clamp(.8, 1.4);
    final paint = Paint();
    for (var i = 0; i < 16; i++) {
      final x = (i * .6180339 + .13) % 1;
      final y = (i * .3819660 + .07 * (i % 3)) % 1;
      final twinkle = math.sin(t * (.7 + .23 * (i % 5)) + i * 2.4);
      final glow = twinkle * twinkle;
      if (glow < .04) continue;
      final r = k * (2.2 + 3.2 * ((i * .37) % 1)) * (.6 + .4 * glow);
      paint.color = (i % 4 == 0 ? color : Colors.white).withValues(
        alpha: .85 * glow,
      );
      canvas.save();
      canvas.translate(size.width * x, size.height * (.06 + .8 * y));
      canvas.scale(r);
      canvas.drawPath(_unit, paint);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant HomeSparkles old) =>
      clock != old.clock || color != old.color;
}

/// 絵の四方の縁を透明になじませて出す。なじませた絵は一度だけ作る（毎フレームの合成をしない）。
/// 絵を読めるまで・作れないときは、縁をなじませずにそのまま出す。
class FeatheredArt extends StatefulWidget {
  const FeatheredArt({super.key, required this.asset, this.opacity = 1});

  final String asset;
  final double opacity;

  @override
  State<FeatheredArt> createState() => _FeatheredArtState();
}

class _FeatheredArtState extends State<FeatheredArt> {
  ui.Image? _baked;
  ImageStream? _stream;
  late final _listener = ImageStreamListener((info, _) {
    final source = info.image;
    ui.Image? baked;
    try {
      baked = _bake(source);
    } catch (e) {
      debugPrint('home art bake error: $e');
    }
    info.dispose();
    if (!mounted) {
      baked?.dispose();
      return;
    }
    setState(() {
      _baked?.dispose();
      _baked = baked;
    });
  });

  static ui.Image _bake(ui.Image source) {
    final bounds = Rect.fromLTWH(
      0,
      0,
      source.width.toDouble(),
      source.height.toDouble(),
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, bounds);
    canvas.saveLayer(bounds, Paint());
    canvas.drawImage(
      source,
      Offset.zero,
      Paint()..filterQuality = FilterQuality.medium,
    );
    final mask = Paint()..blendMode = BlendMode.dstIn;
    void fade(Alignment begin, Alignment end, List<double> stops) =>
        canvas.drawRect(
          bounds,
          mask
            ..shader = LinearGradient(
              begin: begin,
              end: end,
              colors: const [Colors.transparent, Colors.white],
              stops: stops,
            ).createShader(bounds),
        );
    fade(Alignment.topCenter, Alignment.bottomCenter, const [.058, .13]);
    fade(Alignment.centerLeft, Alignment.centerRight, const [0, .2]);
    fade(Alignment.bottomCenter, Alignment.topCenter, const [0, .22]);
    fade(Alignment.centerRight, Alignment.centerLeft, const [0, .1]);
    canvas.restore();
    final picture = recorder.endRecording();
    final image = picture.toImageSync(source.width, source.height);
    picture.dispose();
    return image;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stream = AssetImage(
      widget.asset,
    ).resolve(createLocalImageConfiguration(context));
    if (stream.key == _stream?.key) return;
    _stream?.removeListener(_listener);
    _stream = stream..addListener(_listener);
  }

  @override
  void dispose() {
    _stream?.removeListener(_listener);
    _baked?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final opacity = AlwaysStoppedAnimation(widget.opacity);
    final baked = _baked;
    return baked != null
        ? RawImage(image: baked, fit: BoxFit.fill, opacity: opacity)
        : Image.asset(
            widget.asset,
            fit: BoxFit.fill,
            opacity: opacity,
            excludeFromSemantics: true,
          );
  }
}
