import 'package:flutter/material.dart';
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
