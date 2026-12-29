import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/models/discord_message.dart';
import 'package:raspberry_garden/navigation/app_section.dart';
import 'package:raspberry_garden/navigation/side_menu.dart';
import 'package:raspberry_garden/theme/app_theme.dart';
import 'package:raspberry_garden/widgets/battle/battle_prompt_sheet.dart';
import 'package:raspberry_garden/widgets/battle/battle_result_card.dart';
import 'package:raspberry_garden/widgets/chat/chat_message_list.dart';
import 'package:raspberry_garden/widgets/command_list_sheet.dart';
import 'package:raspberry_garden/widgets/creation/creation_parts.dart';
import 'package:raspberry_garden/widgets/data/data_card.dart';
import 'package:raspberry_garden/widgets/data/data_text_view.dart';
import 'package:raspberry_garden/widgets/garden_ornament.dart';
import 'package:raspberry_garden/widgets/garden_page.dart';
import 'package:raspberry_garden/widgets/info_card.dart';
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
  testWidgets('各画面の説明欄はルールと同じ紙面を一枚だけ重ねる', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: GardenPage(
          header: PageHeader(title: '見出し'),
          body: SingleChildScrollView(
            child: Column(
              children: [
                DataCard(text: '検索結果'),
                CreationSection(title: '能力値', child: Text('説明')),
                InfoCard(text: '案内'),
                BattleResultCard(result: null),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Image>(find.byType(Image).first).color, isNull);
    for (final type in [DataCard, CreationSection, InfoCard, BattleResultCard]) {
      final card = find.descendant(of: find.byType(type), matching: find.byType(Container)).first;
      final paper = tester.widget<Container>(card).decoration! as BoxDecoration;
      expect(paper.color, AppColors.cream.withValues(alpha: AppColors.descriptionOpacity), reason: '$type');
    }
  });

  testWidgets('データの囲みの文章は、スクロールしてもコピーのボタンの印に重ならない', (tester) async {
    tester.view.physicalSize = const Size(390, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final long = '長い行の文章' * 12;
    await tester.pumpWidget(
      _screen(
        Center(
          child: DataCard(text: '$long\n【料金】$long\n《精霊石》$long\n$long\n$long', maxHeight: 200),
        ),
      ),
    );
    final icon = tester.getRect(find.byIcon(Icons.content_copy_rounded));
    void clear() {
      for (final e in find.descendant(of: find.byType(DataTextView), matching: find.byType(RichText)).evaluate()) {
        expect(tester.getRect(find.byWidget(e.widget)).right, lessThanOrEqualTo(icon.left));
      }
    }

    clear();
    await tester.drag(find.byType(DataTextView), const Offset(0, -80));
    await tester.pump();
    clear();
    expect(tester.getRect(find.byIcon(Icons.content_copy_rounded)), icon);
  });

  testWidgets('チャットのアイコンには花を重ねず、画像のない人の頭文字を表示する', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _screen(
        ChatMessageList(
          messages: [
            DiscordMessage(user: 'ルシア', content: 'こんにちは', time: DateTime(2026), mine: false),
          ],
          scrollController: scroll,
        ),
      ),
    );
    expect(find.text('ル'), findsOneWidget);
    expect(find.byType(GardenBlossom), findsNothing);
  });

  testWidgets('自分の発言は初期の苺色のグラデーションに白抜きで表示する', (tester) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _screen(
        ChatMessageList(
          messages: [
            DiscordMessage(user: '自分', content: '庭に行こう', time: DateTime(2026), mine: true),
            DiscordMessage(user: 'ルシア', content: 'いいね', time: DateTime(2026), mine: false),
          ],
          scrollController: scroll,
        ),
      ),
    );

    final message = find.text('庭に行こう');
    expect(tester.widget<Text>(message).textSpan?.style?.color, Colors.white);
    expect(tester.widget<Text>(find.text('いいね')).textSpan?.style?.color, AppColors.ink);
    final bubble = find.ancestor(of: message, matching: find.byType(DecoratedBox));
    final decoration = tester.widget<DecoratedBox>(bubble.first).decoration as BoxDecoration;
    expect(
      decoration.gradient,
      const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFF58FAE), Color(0xFFE2557F)],
      ),
    );
  });

  testWidgets('小さい画面でスキルを複数選び、選んだ順に決定できる', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final sent = <String>[];
    const prompt = BattlePrompt(
      text: '使用するスキルを選択してください。',
      choices: [
        BattleChoice(value: '1', label: '月光'),
        BattleChoice(value: '2', label: '応急手当'),
        BattleChoice(value: '3', label: 'とても長い名前のスキルも画面の幅に合わせる'),
      ],
      maxSelections: 2,
    );
    await tester.pumpWidget(
      _screen(
        Align(
          alignment: Alignment.bottomCenter,
          child: BattlePromptSheet(
            prompt: prompt,
            title: prompt.heading,
            onAnswer: sent.add,
            onSendText: sent.add,
            onEmergencyClose: () {},
          ),
        ),
      ),
    );
    expect(find.byType(BackdropFilter), findsOneWidget);
    expect(tester.widget<Text>(find.text(prompt.heading)).style?.color, AppColors.raspberry);
    for (final name in ['応急手当', '月光', '決める']) {
      final label = find.text(name);
      await tester.ensureVisible(label);
      await tester.pumpAndSettle();
      await tester.tap(label);
      await tester.pumpAndSettle();
      if (name == '応急手当') {
        expect(tester.widget<Text>(label).style?.color, Colors.white);
        expect(tester.widget<Text>(find.text('月光')).style?.color, AppColors.raspberry);
        expect(tester.widget<Text>(find.text('決める')).style?.color, Colors.white);
      }
    }
    expect(sent, ['?s 2 1']);
    expect(tester.takeException(), isNull);
  });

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

  testWidgets('小さい画面のメニューでも閉じる操作とキャラクター作成、末尾の項目に届く', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 568));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    AppSection? picked;
    var closed = false;
    await tester.pumpWidget(
      _screen(
        SideMenu(
          animation: const AlwaysStoppedAnimation(1),
          selected: AppSection.equipment,
          onSelect: (s) => picked = s,
          onClose: () => closed = true,
        ),
      ),
    );
    await tester.tap(find.byTooltip('閉じる'));
    expect(closed, isTrue);
    final creation = find.text('キャラクター作成');
    await tester.ensureVisible(creation);
    await tester.pumpAndSettle();
    await tester.tap(creation);
    expect(picked, AppSection.creation);
    final last = find.text('ルール');
    await tester.ensureVisible(last);
    await tester.pumpAndSettle();
    await tester.tap(last);
    expect(picked, AppSection.rules);
    expect(tester.takeException(), isNull);
  });
}
