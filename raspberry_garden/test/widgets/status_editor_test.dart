import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/character.dart';
import 'package:raspberry_garden/pages/character_text_page.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/widgets/character/character_action_sheets.dart';
import 'package:raspberry_garden/widgets/character/character_text_view.dart';

import '../models/character_status_edit_test.dart' show statusSample;

const _resources =
    '✥ページ1\n●リソース\n【HP】50/660【SP】40/66\n【SAN】700/726【MP】43/43\n【倍率】1.0\n●状態\n';

/// ステータスとリソースの文章を表示し、押した要素を StatusEditor の窓に渡す画面。
Widget _host(List<String> sent, {String status = statusSample}) {
  final actions = CharacterActions(
    busy: false,
    page: 1,
    texts: {
      statusPath: CharacterText(name: '戦士テスト', text: status),
      '/api/character/resources': CharacterText(
        name: '戦士テスト',
        text: _resources,
      ),
    },
    send: (command) async => sent.add(command),
  );
  const editor = StatusEditor();
  return MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => SingleChildScrollView(
          child: Column(
            children: [
              for (final text in [status, _resources])
                CharacterTextView(
                  text: text,
                  canTap: editor.canTap,
                  onTap: (tap) => editor.open(context, actions, tap),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// 一覧の名前・見出しの札。
Finder _card(String text) =>
    find.ancestor(of: find.text(text), matching: find.byType(InkWell)).first;

/// 【ラベル】の札（「生命  66(…)」の形で出る）。
Finder _label(String label) => find
    .ancestor(
      of: find.textContaining(RegExp('^$label  '), findRichText: true),
      matching: find.byType(InkWell),
    )
    .first;

Future<void> _open(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _submit(WidgetTester tester, String label) async {
  final button = find.widgetWithText(BattlePillButton, label);
  await tester.ensureVisible(button);
  await tester.tap(button);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('基本の欄を押すと、?set sta でまとめて設定する', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _label('種族'));
    expect(find.text('基本'), findsWidgets);
    // 名前の欄（変えない値）はそのまま、ライフパス2を変える
    await tester.enterText(find.widgetWithText(TextField, '予言の子'), '勤勉');
    await tester.pump();
    await _submit(tester, 'この値にする');
    expect(sent, ['?set sta エルフ 女性 ブルジョワ 勤勉 マーゼランド王国']);
  });

  testWidgets('能力値を押すと、成長などの内訳を ?set で設定する', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _label('生命'));
    expect(find.text('能力値：生命'), findsOneWidget);
    // 変えるまでは送れない
    await _submit(tester, 'この値にする');
    expect(sent, isEmpty);
    final growth = find.byType(TextField).at(1);
    await tester.enterText(growth, '5');
    await tester.pump();
    await _submit(tester, 'この値にする');
    expect(sent, ['?set vit 60 5 0 0 0 1.1']);
  });

  testWidgets('属性値とリソースの最大値も、内訳を設定する', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _label('火属性'));
    await tester.enterText(find.byType(TextField).at(1), '3');
    await tester.pump();
    await _submit(tester, 'この値にする');

    await _open(tester, _label('MP最大値'));
    expect(find.text('リソースの最大値'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(7), '15');
    await tester.pump();
    await _submit(tester, 'この値にする');
    expect(sent, ['?set fire 50 3 1', '?set resrate 1 1 1.1 1 0 0 0 15']);
  });

  testWidgets('数でないものは送れない', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _label('生命'));
    await tester.enterText(find.byType(TextField).first, 'あ');
    await tester.pump();
    expect(find.text('整数を入れてください'), findsOneWidget);
    await _submit(tester, 'この値にする');
    expect(sent, isEmpty);
  });

  testWidgets('レベル・経験値・決意と今のリソースは、新しい値との差を送る', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _label('経験値'));
    await tester.enterText(find.byType(TextField), '25');
    await tester.pump();
    await _submit(tester, '25 にする');

    await _open(tester, _label('レベル'));
    await tester.tap(find.widgetWithText(BattlePillButton, '＋'));
    await tester.pump();
    await _submit(tester, '2 にする');

    await _open(tester, _label('HP'));
    expect(find.text('今のHP'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '660');
    await tester.pump();
    await _submit(tester, '660 にする');
    expect(sent, ['?exp -5', '?level 1', '?hp 610']);
  });

  testWidgets('習得スキルなどは、見出しで足し、名前で外す', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _card('習得スキル'));
    expect(find.text('習得スキルに足す'), findsOneWidget);
    // 今ある名前は足せない
    await tester.enterText(find.byType(TextField), 'パリィ');
    await tester.pump();
    await _submit(tester, '足す');
    expect(sent, isEmpty);
    await tester.enterText(find.byType(TextField), 'ガード');
    await tester.pump();
    await _submit(tester, '足す');

    await _open(tester, _card('習得特性'));
    await tester.enterText(find.byType(TextField), '剛腕');
    await tester.pump();
    await _submit(tester, '足す');

    await _open(tester, _card('女神ウタレアの加護'));
    expect(find.text('習得称号：女神ウタレアの加護'), findsOneWidget);
    await _submit(tester, '外す');
    expect(sent, [
      '?add sta 習得スキル ガード',
      '?add sta 習得特性 剛腕',
      '?remove sta 習得称号 女神ウタレアの加護',
    ]);
  });

  testWidgets('ディスティニースパイクは、見出しで足し、名前で個数を変える', (tester) async {
    final sent = <String>[];
    await tester.pumpWidget(_host(sent));
    await _open(tester, _card('ディスティニースパイク'));
    await tester.enterText(find.byType(TextField), '一般');
    await tester.pump();
    await _submit(tester, '足す');

    await _open(tester, _card('スラッシュ3rd'));
    expect(find.text('ディスティニースパイク：スラッシュ'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '0');
    await tester.pump();
    await _submit(tester, '0 にする');
    expect(sent, ['?sta ディスティニースパイク 一般 1', '?sta ディスティニースパイク スラッシュ -2']);
  });

  testWidgets('特殊ステートの宿回数・クエスト回数は残りの差を、行動不能は ?down を送る', (tester) async {
    final sent = <String>[];
    const daily =
        '$statusSample●特殊ステート\n【宿回数】残り2/3\n【クエスト回数】残り3/3\n【行動不能】12/18 6:00まで\n【最後に訪れた町】ハーセルドルフ\n';
    await tester.pumpWidget(_host(sent, status: daily));
    // 最後に訪れた町は表示だけ（押して変える欄ではない）
    expect(find.textContaining('ハーセルドルフ', findRichText: true), findsOneWidget);
    expect(
      find.ancestor(
        of: find.textContaining('ハーセルドルフ', findRichText: true),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
    await _open(tester, _label('宿回数'));
    await tester.enterText(find.byType(TextField), '3');
    await tester.pump();
    await _submit(tester, '3 にする');

    await _open(tester, _label('クエスト回数'));
    await tester.enterText(find.byType(TextField), '1');
    await tester.pump();
    await _submit(tester, '1 にする');

    await _open(tester, _label('行動不能'));
    await _submit(tester, '解除する');
    expect(sent, ['?inn 1', '?quest -2', '?down off']);
  });
}
