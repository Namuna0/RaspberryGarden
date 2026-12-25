import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/navigation/page_fade.dart';

void main() {
  Widget page(int number, VoidCallback onTap, {bool still = false}) =>
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: Stack(
            fit: StackFit.expand,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: Text('$number'),
              ),
              PageFade(page: number),
            ],
          ),
        ),
      );

  double opacity(WidgetTester tester) =>
      tester.widget<Image>(find.byType(Image)).opacity!.value;

  testWidgets('画面が変わると背景の絵を重ね、透かして消す。下の画面は押せる', (tester) async {
    var taps = 0;
    await tester.pumpWidget(page(1, () => taps++));
    expect(find.byType(Image), findsNothing);

    await tester.pumpWidget(page(2, () => taps++));
    expect(opacity(tester), 1);
    await tester.tapAt(const Offset(200, 200));
    expect(taps, 1);
    await tester.pump();
    await tester.pump(PageFade.duration ~/ 2);
    expect(opacity(tester), inExclusiveRange(0, .5));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);

    // 同じ画面のままなら流さない
    await tester.pumpWidget(page(2, () => taps++));
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('動きを減らす設定なら流さない', (tester) async {
    await tester.pumpWidget(page(1, () {}, still: true));
    await tester.pumpWidget(page(2, () {}, still: true));
    expect(find.byType(Image), findsNothing);
  });
}
