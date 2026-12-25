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

  testWidgets('粒は、触ったところの上から時計回りに円を描いて生まれ、大きさを変えずに、生まれた順に薄くなって消える', (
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

    /// 中心から見た4つの区画（右上から時計回り）の、描かれている濃さと画素の数。
    Future<List<({int ink, int pixels})>> drawn() async {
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
      ({int ink, int pixels}) area(int left, int top) {
        var ink = 0, pixels = 0;
        for (var y = top; y < top + 54; y++) {
          for (var x = left; x < left + 54; x++) {
            final dark = 255 - data.getUint8((y * width + x) * 4 + 1);
            ink += dark;
            if (dark > 1) pixels++;
          }
        }
        return (ink: ink, pixels: pixels);
      }

      return [area(206, 140), area(206, 206), area(140, 206), area(140, 140)];
    }

    // はじめは、右上だけ
    await tester.pump(const Duration(milliseconds: 80));
    final first = await drawn();
    expect(first[0].ink, greaterThan(1000));
    expect(first[2].pixels, 0);
    expect(first[3].pixels, 0);

    // 右上の粒は、薄くなっても、描かれている広さは減らない
    await tester.pump(const Duration(milliseconds: 120));
    final open = await drawn();
    await tester.pump(const Duration(milliseconds: 120));
    final fading = await drawn();
    expect(fading[0].ink, lessThan(open[0].ink * .7));
    expect(fading[0].pixels, greaterThan(open[0].pixels * .9));

    // 1周したところでは、左上まで描かれていて、右上はもう消えかけている
    await tester.pump(const Duration(milliseconds: 180));
    final lap = await drawn();
    expect(lap[3].ink, greaterThan(1000));
    expect(lap[0].ink, lessThan(first[0].ink * .2));

    // 最後に残るのは、ほぼ左上だけ（最後の粒は、少し右へ流れる）
    await tester.pump(const Duration(milliseconds: 240));
    final last = await drawn();
    expect(last[0].ink, lessThan(last[3].ink * .05));
    expect(last[3].ink, greaterThan(300));
    expect(last[3].ink, greaterThan(last[2].ink));

    await tester.pumpAndSettle();
    expect((await drawn()).map((a) => a.pixels), everyElement(0));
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
