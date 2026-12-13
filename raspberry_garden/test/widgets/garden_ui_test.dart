import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/side_menu.dart';
import 'package:raspberry_garden/theme/app_theme.dart';
import 'package:raspberry_garden/widgets/command_list_sheet.dart';
import 'package:raspberry_garden/widgets/garden_ornament.dart';
import 'package:raspberry_garden/widgets/page_header.dart';
import 'package:raspberry_garden/widgets/pill_input_bar.dart';

Widget _screen(Widget child) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: MediaQuery(
      data: const MediaQueryData(size: Size(320, 568), textScaler: TextScaler.linear(1.5)),
      child: child,
    ),
  ),
);

void main() {
  testWidgets('狭い画面で文字を大きくしても長い部屋名と左右の操作が重ならない', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = TextEditingController();
    final focus = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focus.dispose);
    final actions = <String>[];
    await tester.pumpWidget(
      _screen(
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              PageHeader(title: 'とても長い名前を付けた庭園の談話室', onMenu: () => actions.add('menu')),
              const Spacer(),
              Row(
                children: [
                  CommandListButton(onTap: () => actions.add('commands')),
                  const SizedBox(width: 8),
                  Expanded(
                    child: PillInputBar(
                      controller: controller,
                      focusNode: focus,
                      hintText: 'メッセージを入力',
                      buttonIcon: Icons.send_rounded,
                      onSubmit: () => actions.add(controller.text),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(GardenSprig), findsNothing);
    await tester.tap(find.byTooltip('メニュー'));
    await tester.tap(find.text('コマンド'));
    await tester.enterText(find.byType(TextField), 'こんにちは');
    await tester.tap(find.byTooltip('送信'));
    await tester.pumpAndSettle();
    expect(actions, ['menu', 'commands', 'こんにちは']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('小さい画面のメニューでも閉じる操作と末尾の項目に届く', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    AppSection? picked;
    var closed = false;
    await tester.pumpWidget(
      _screen(
        SideMenu(
          animation: const AlwaysStoppedAnimation(1),
          selected: AppSection.creation,
          onSelect: (s) => picked = s,
          onClose: () => closed = true,
        ),
      ),
    );
    await tester.tap(find.byTooltip('閉じる'));
    expect(closed, isTrue);
    final last = find.text('ルール');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    expect(picked, AppSection.rules);
    expect(tester.takeException(), isNull);
  });
}
