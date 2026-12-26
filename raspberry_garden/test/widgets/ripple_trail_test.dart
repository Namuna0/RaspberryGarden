import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/widgets/ripple_trail.dart';

void main() {
  Widget app({bool reduceMotion = false, VoidCallback? onTap}) => MaterialApp(
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: RippleTrail(child: child!),
    ),
    home: Scaffold(
      body: Center(
        child: ElevatedButton(onPressed: onTap, child: const Text('ボタン')),
      ),
    ),
  );

  RippleTrailState state(WidgetTester tester) =>
      tester.state<RippleTrailState>(find.byType(RippleTrail));

  testWidgets('触った瞬間だけ波紋が出て、なぞっても増えず、時間がたつと消える', (tester) async {
    await tester.pumpWidget(app());
    expect(state(tester).count, 0);

    final gesture = await tester.startGesture(const Offset(100, 100));
    await tester.pump();
    expect(state(tester).count, 1);

    await gesture.moveTo(const Offset(240, 100));
    await tester.pump(const Duration(milliseconds: 16));
    // なぞっても跡は残さない
    expect(state(tester).count, 1);
    await gesture.up();

    // 消えたあとは描き直しも止まる（pumpAndSettle が終わる）
    await tester.pumpAndSettle();
    expect(state(tester).count, 0);
  });

  testWidgets('触った瞬間から、粒がどの向きへも一斉に散って、大きさを変えずに透けて消える', (tester) async {
    const key = ValueKey('shot');
    await tester.pumpWidget(
      const RepaintBoundary(
        key: key,
        child: MediaQuery(
          data: MediaQueryData(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: RippleTrail(child: ColoredBox(color: Colors.white)),
          ),
        ),
      ),
    );
    const center = Offset(200, 200);
    await (await tester.startGesture(center)).up();
    await tester.pump();

    /// 実際の画面のように、少しずつ進める。
    Future<void> advance(int milliseconds) async {
      for (var ms = 0; ms < milliseconds; ms += 10) {
        await tester.pump(const Duration(milliseconds: 10));
      }
    }

    /// 中心から見た4つの区画（右上から時計回り）の濃さと、描かれている画素の数、中心からの離れの平均。
    Future<({List<int> ink, int pixels, double reach})> drawn() async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      final (width, data) = (await tester.runAsync(() async {
        final image = await boundary.toImage();
        final bytes = await image.toByteData();
        final width = image.width;
        image.dispose();
        return (width, bytes!);
      }))!;
      final ink = [0, 0, 0, 0];
      var pixels = 0;
      var reach = 0.0;
      for (var y = 110; y < 290; y++) {
        for (var x = 110; x < 290; x++) {
          final dark = 255 - data.getUint8((y * width + x) * 4 + 1);
          if (dark <= 1) continue;
          pixels++;
          reach += (Offset(x.toDouble(), y.toDouble()) - center).distance;
          // 境目の花は、どちらにも数えない
          if ((x - 200).abs() < 8 || (y - 200).abs() < 8) continue;
          final right = x > 200, top = y < 200;
          ink[right ? (top ? 0 : 1) : (top ? 3 : 2)] += dark;
        }
      }
      return (
        ink: ink,
        pixels: pixels,
        reach: pixels == 0 ? 0.0 : reach / pixels,
      );
    }

    // 触ったそのコマから、どの向きにも粒がいる（円を描いて待つことはしない）
    final first = await drawn();
    for (final ink in first.ink) {
      expect(ink, greaterThan(0));
    }

    // 次のコマからもう外へ動いていて、0.1秒で大きく広がる
    await advance(20);
    final next = await drawn();
    expect(next.reach, greaterThan(first.reach * 1.15));
    await advance(80);
    final spread = await drawn();
    expect(spread.reach, greaterThan(first.reach * 2));
    for (final ink in spread.ink) {
      expect(ink, greaterThan(1000));
    }

    // 粒は縮まないので、離れていくあいだ、描かれている広さは減らない
    await advance(80);
    final far = await drawn();
    expect(far.reach, greaterThan(spread.reach));
    expect(far.pixels, greaterThan(spread.pixels * .9));

    // 散りながら、どの向きも同じように薄くなる
    await advance(250);
    final fading = await drawn();
    expect(fading.reach, greaterThan(far.reach));
    for (var i = 0; i < 4; i++) {
      expect(fading.ink[i], lessThan(far.ink[i] * .6));
      expect(fading.ink[i], greaterThan(0));
    }

    await tester.pumpAndSettle();
    expect((await drawn()).pixels, 0);

    // 次のコマまで画面が引っかかっても、散り始めは飛ばさない
    await (await tester.startGesture(center)).up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect((await drawn()).reach, lessThan(spread.reach));
    await tester.pumpAndSettle();
  });

  testWidgets('下の画面の操作は、そのまま届く', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(onTap: () => taps++));
    await tester.tap(find.text('ボタン'));
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('動きを減らす設定では出さない', (tester) async {
    await tester.pumpWidget(app(reduceMotion: true));
    final gesture = await tester.startGesture(const Offset(100, 100));
    await gesture.moveTo(const Offset(240, 100));
    await tester.pump();
    expect(state(tester).count, 0);
    await gesture.up();
  });
}
