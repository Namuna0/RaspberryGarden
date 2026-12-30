import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/pages/placeholder_page.dart';

void main() {
  test('農地は冒険のすぐ下、活動はバトルのすぐ上。記録の画面はステータスの仲間', () {
    const values = AppSection.values;
    expect(
      values.indexOf(AppSection.farm),
      values.indexOf(AppSection.adventure) + 1,
    );
    expect(
      values.indexOf(AppSection.activity),
      values.indexOf(AppSection.battle) - 1,
    );
    expect(AppSection.statusGroup, [
      AppSection.status,
      AppSection.inventory,
      AppSection.equipment,
      AppSection.farmRecord,
      AppSection.housingRecord,
      AppSection.achievement,
    ]);
    for (final s in AppSection.statusGroup) {
      expect(s.menuSection, AppSection.status);
      expect(AppSection.menu.contains(s), s == AppSection.status);
    }
    // スキル習得は、切り替えには並べず、ステータスから開く
    expect(AppSection.skillLearning.menuSection, AppSection.status);
    expect(AppSection.menu, isNot(contains(AppSection.skillLearning)));
    expect(AppSection.farm.menuSection, AppSection.farm);
  });

  for (final section in [AppSection.housingRecord]) {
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
