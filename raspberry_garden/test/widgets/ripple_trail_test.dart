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

  testWidgets('円は、触ったところの上から時計回りに描かれ、先に描いたところから消えていく（まとめて回らない）', (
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

    /// 中心から見た4つの区画（右上から時計回り）の、描かれている濃さ。
    Future<List<int>> inked() async {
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
      int area(int left, int top) {
        var sum = 0;
        for (var y = top; y < top + 80; y++) {
          for (var x = left; x < left + 80; x++) {
            sum += 255 - data.getUint8((y * width + x) * 4 + 1);
          }
        }
        return sum;
      }

      return [area(210, 110), area(210, 210), area(110, 210), area(110, 110)];
    }

    // はじめは、右上だけ
    await tester.pump(const Duration(milliseconds: 80));
    final first = await inked();
    expect(first[0], greaterThan(5000));
    expect(first[2], 0);
    expect(first[3], 0);

    // 1周したところでは、左上まで描かれていて、右上はもう薄い
    await tester.pump(const Duration(milliseconds: 400));
    final lap = await inked();
    expect(lap[3], greaterThan(5000));
    expect(lap[0], lessThan(first[0]));

    // 残るのは、最後に描いた左上だけ
    await tester.pump(const Duration(milliseconds: 260));
    final last = await inked();
    expect(last[0], lessThan(500));
    expect(last[3], greaterThan(last[2]));
    expect(last[3], greaterThan(1000));

    await tester.pumpAndSettle();
    expect(await inked(), [0, 0, 0, 0]);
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
