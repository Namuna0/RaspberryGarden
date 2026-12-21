import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/pages/placeholder_page.dart';

void main() {
  test('農地は冒険のすぐ下、記録の画面は装備の下に並ぶ', () {
    const values = AppSection.values;
    expect(
      values.indexOf(AppSection.farm),
      values.indexOf(AppSection.adventure) + 1,
    );
    expect(
      values.sublist(
        values.indexOf(AppSection.equipment) + 1,
        values.indexOf(AppSection.equipment) + 4,
      ),
      [AppSection.achievement, AppSection.farmRecord, AppSection.housingRecord],
    );
  });

  for (final section in [
    AppSection.achievement,
    AppSection.farmRecord,
    AppSection.housingRecord,
    AppSection.farm,
  ]) {
    testWidgets('${section.label}：仮の画面で、見出しと準備中を出す', (tester) async {
      var menu = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: PlaceholderPage(
            title: section.label,
            icon: section.icon,
            onOpenMenu: () => menu++,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(section.label), findsOneWidget);
      expect(find.text('準備中'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
