import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_theme.dart';

/// 花吹雪の素材。立体の花びら3種と花が1回転するあいだの絵を並べた1枚（1種36コマ、18コマで折り返し）。
const petalSheet = 'assets/images/petals.webp';
const _frames = 36, _cell = 112.0;

/// 町と戦闘の行き来の花吹雪：左下から吹き込んだ風が、魔法陣の脇を抜けて右上へ流れる。
/// 奥は小さくゆっくり、手前は大きく速く流し、画面に奥行きを出す。
/// 画面を入れ替えたら新しい花びらは吹き込まず、残りが吹き抜けて終わる。
class PetalGustPainter extends CustomPainter {
  PetalGustPainter({
    required this.progress,
    required this.seconds,
    required this.turnedAt,
    required super.repaint,
  });

  /// 0 から 1 で前の画面が消え、1 から 2 で次の画面が現れる。
  final double Function() progress;

  /// 風が吹き始めてからの秒数。
  final double Function() seconds;

  /// 画面を入れ替えた時の秒数（まだなら null）。
  final double? Function() turnedAt;

  /// 花びらの濃さ。
  static const opacity = .25;

  static ui.Image? _sheet;
  static Future<void>? _loading;

  /// 素材を読み込んでおく（読み込めていないあいだは、花びらなしで進める）。
  static Future<void> load() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final data = await rootBundle.load(petalSheet);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      _sheet = (await codec.getNextFrame()).image;
      codec.dispose();
    } catch (e) {
      debugPrint('petal sheet error: $e');
    }
  }

  /// 1秒に流れる花びらの層。[slots] 枚を [trip] 秒かけて横切らせ、抜けたら次の花びらにする。
  static const _far = _Layer(slots: 60, trip: 2.6, small: 7, large: 13);
  static const _mid = _Layer(slots: 62, trip: 1.5, small: 17, large: 34);
  static const _bloom = _Layer(slots: 7, trip: 1.65, small: 34, large: 50);

  @override
  void paint(Canvas canvas, Size size) {
    final sheet = _sheet;
    if (sheet == null) return;
    final t = progress(), s = seconds(), end = turnedAt();
    final wide = math
        .sqrt(size.width * size.height / (390 * 844))
        .clamp(.8, 2.2);
    final batch = _Batch();
    // 奥から手前へ重ねる
    for (final (n, layer) in [_far, _mid, _bloom].indexed) {
      // 広い画面では、大きくしすぎずに枚数を増やす
      final count = (layer.slots * math.pow(wide, 1.3)).round();
      for (var i = 0; i < count; i++) {
        final beat = s / layer.trip - _rand(i, n, 0);
        // 奥の花びらは、初めから空中にあるものとして、その場に現れる
        if (beat < 0 && n != 0) continue;
        final round = beat.floor();
        final u = beat - round;
        if (end != null && n != 0 && s - u * layer.trip > end) continue;
        _petal(batch, size, layer, n, i + (round + 2) * 997, i, u, s, t, wide);
      }
    }
    batch.draw(canvas, sheet);
  }

  void _petal(
    _Batch batch,
    Size size,
    _Layer layer,
    int n,
    int seed,
    int slot,
    double u,
    double s,
    double t,
    double wide,
  ) {
    double r(int k) => _rand(seed, n, k);
    // 風の通り道：左下から入り、弧を描いて右上へ抜ける。lane は道の中での位置
    final even = (slot * .618034 + r(1) * .25) % 1 * 2 - 1;
    // 風の筋の中ほどに集まり、外れるほどまばらになる
    final lane = even * (.28 + .72 * even * even);
    final margin = layer.large * wide;
    final w = size.width, h = size.height;
    final x = ui.lerpDouble(-margin, w + margin, u)!;
    final rise = Curves.easeInOutSine.transform(u);
    final bow = math.sin(u * math.pi);
    final y =
        ui.lerpDouble(h * .74, h * .26, rise)! +
        lane * h * (.46 + .14 * bow) +
        math.sin(u * 7 + r(2) * 6.3) * (10 + 16 * r(3));
    final side =
        ui.lerpDouble(layer.small, layer.large, r(4) * r(4))! * math.sqrt(wide);

    // ひらひらと裏返りながら、向きもゆっくり変わる。種類ごとに回る速さを変える
    final kind = n == 2 ? 3 : slot % 3;
    final spin = (n == 2 ? .34 : .5 + .5 * r(5)) * (r(6) < .5 ? -1 : 1);
    final frame = ((r(7) + s * spin) * _frames).floor() % _frames;
    final turn =
        r(8) * math.pi * 2 * (n == 2 ? .12 : 1) +
        (n == 2 ? .5 : 1.3) * math.sin(s * (1.1 + r(9)) + r(2) * 6.3);

    // 入るとき・抜けるときに、端で急に現れたり消えたりしない
    final appear = n == 0 ? Curves.easeInOut.transform(t.clamp(0.0, 1.0)) : 1.0;
    final leave = 1 - Curves.easeIn.transform((t - 1).clamp(0.0, 1.0));
    final depth = n == 0 ? .7 : 1.0;
    batch.add(
      source: Rect.fromLTWH(
        frame % 18 * _cell,
        (kind * 2 + frame ~/ 18) * _cell,
        _cell,
        _cell,
      ),
      at: Offset(x, y),
      // 絵の中の花びらは、枠の4分の3ほどの大きさ
      scale: side / (.75 * _cell),
      turn: turn,
      alpha: opacity * depth * appear * leave,
    );
  }

  @override
  bool shouldRepaint(PetalGustPainter old) => false;
}

class _Layer {
  const _Layer({
    required this.slots,
    required this.trip,
    required this.small,
    required this.large,
  });

  final int slots;
  final double trip;
  final double small;
  final double large;
}

/// 同じ番号なら、いつも同じ 0 から 1 の値（コマごとに花びらの道筋が変わらないように）。
double _rand(int a, int b, int c) {
  final v = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453;
  return v - v.floorToDouble();
}

/// 花びらをまとめて1回で描く（1枚ずつ描くより軽い）。
class _Batch {
  final _transforms = <double>[];
  final _rects = <double>[];
  final _colors = <int>[];

  void add({
    required Rect source,
    required Offset at,
    required double scale,
    required double turn,
    required double alpha,
  }) {
    if (alpha <= .004) return;
    final c = math.cos(turn) * scale, s = math.sin(turn) * scale;
    final half = source.width / 2;
    _transforms.addAll([
      c,
      s,
      at.dx - c * half + s * half,
      at.dy - s * half - c * half,
    ]);
    _rects.addAll([source.left, source.top, source.right, source.bottom]);
    _colors.add((alpha * 255).round() << 24 | 0xFFFFFF);
  }

  void draw(Canvas canvas, ui.Image sheet) {
    if (_colors.isEmpty) return;
    canvas.drawRawAtlas(
      sheet,
      Float32List.fromList(_transforms),
      Float32List.fromList(_rects),
      Int32List.fromList(_colors),
      BlendMode.modulate,
      null,
      Paint()
        ..filterQuality = FilterQuality.medium
        ..colorFilter = AppSkins.current.value == AppSkin.noir ? _ivory : null,
    );
  }

  /// 黒の着せ替えでは、地図の絵になじむ象牙色の花びらにする。
  static const _ivory = ColorFilter.matrix([
    .25, .55, .10, 0, 38, //
    .24, .54, .10, 0, 24, //
    .20, .46, .10, 0, 6, //
    0, 0, 0, 1, 0, //
  ]);
}
