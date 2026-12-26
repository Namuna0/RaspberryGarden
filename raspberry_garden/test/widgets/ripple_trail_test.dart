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

  testWidgets('触った瞬間から円を描くように粒が現れ、現れたものから留まらずに散って、大きさを変えずに透けて消える', (
    tester,
  ) async {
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

    /// 中心から見た4つの区画（右上から時計回り＝1回目に円を描く順）ごとの、濃さと、中心からの離れの平均。
    Future<({List<int> ink, List<double> reach})> drawn() async {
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
      final pixels = [0, 0, 0, 0];
      final reach = [0.0, 0.0, 0.0, 0.0];
      for (var y = 110; y < 290; y++) {
        for (var x = 110; x < 290; x++) {
          final dark = 255 - data.getUint8((y * width + x) * 4 + 1);
          if (dark <= 1) continue;
          final right = x >= 200, top = y < 200;
          final i = right ? (top ? 0 : 1) : (top ? 3 : 2);
          ink[i] += dark;
          pixels[i]++;
          reach[i] += (Offset(x.toDouble(), y.toDouble()) - center).distance;
        }
      }
      return (
        ink: ink,
        reach: [
          for (var i = 0; i < 4; i++)
            pixels[i] == 0 ? 0.0 : reach[i] / pixels[i],
        ],
      );
    }

    // 触ったそのコマから、円の描き始めが見えている（まだ反対側には無い）
    final first = await drawn();
    expect(first.ink[0], greaterThan(0));
    expect(first.ink[2], 0);

    // 円を描いているあいだに、先に現れた粒はもう外へ動いている
    await advance(70);
    final half = await drawn();
    expect(half.ink[1], greaterThan(0));
    expect(half.ink[3], lessThan(half.ink[0] / 4));
    expect(half.reach[0], greaterThan(first.reach[0] * 1.2));

    // 0.13秒で1周する。先に現れたところほど遠く、円のまま留まっていない
    await advance(60);
    final round = await drawn();
    for (final ink in round.ink) {
      expect(ink, greaterThan(1000));
    }
    expect(round.reach[0], greaterThan(half.reach[0]));
    expect(round.reach[0], greaterThan(round.reach[3] * 1.3));

    // そのまま外へ広がり続ける
    await advance(100);
    final far = await drawn();
    expect(far.reach[3], greaterThan(round.reach[3] * 1.3));

    // 散りながら、どの向きも薄くなって消える
    await advance(230);
    final fading = await drawn();
    for (var i = 0; i < 4; i++) {
      expect(fading.ink[i], lessThan(far.ink[i] * .7));
      expect(fading.ink[i], greaterThan(0));
    }
    await tester.pumpAndSettle();
    expect((await drawn()).ink, [0, 0, 0, 0]);

    // 次のコマまで画面が引っかかっても、円を描くところは飛ばさない
    await (await tester.startGesture(center)).up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final stalled = await drawn();
    expect(stalled.ink.where((ink) => ink == 0), isNotEmpty);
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
