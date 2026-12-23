import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/widgets/beta_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('合言葉が合うまで中の画面を作らず、一度合えば次から聞かない', (tester) async {
    SharedPreferences.setMockInitialValues({});
    const app = MaterialApp(home: BetaGate(child: Text('ホーム')));
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('ホーム'), findsNothing);
    expect(find.text('β版アクセスパスワード'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'ちがう');
    await tester.tap(find.text('入る'));
    await tester.pumpAndSettle();
    expect(find.text('パスワードが違います。'), findsOneWidget);
    expect(find.text('ホーム'), findsNothing);

    await tester.enterText(find.byType(TextField), 'むに ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('ホーム'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('ホーム'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
