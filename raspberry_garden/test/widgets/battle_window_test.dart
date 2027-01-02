import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/widgets/battle/battle_controls.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/models/pending_gain.dart';
import 'package:raspberry_garden/widgets/battle/battle_prompt_sheet.dart';
import 'package:raspberry_garden/widgets/battle/battle_result_card.dart';

Widget _host(Widget child) => MaterialApp(
  home: Scaffold(body: Center(child: child)),
);

void main() {
  testWidgets('宣言の窓は、スキルの詳細を出し、宣言と取消を押すとそのコマンドを返す', (tester) async {
    final sent = <String>[];
    const prompt = BattlePrompt(
      text: 'ミルフィ：《マナアロー》\n対象：チルピッピA\n発動ロール：1d100 目標50 => 成功率50%',
      kind: 'declare',
      buttons: [
        BattlePromptButton(label: '宣言', command: '?y', style: 'success'),
        BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
      ],
    );
    await tester.pumpWidget(
      _host(
        BattlePromptSheet(
          prompt: prompt,
          title: prompt.heading,
          onAnswer: sent.add,
          onSendText: (_) {},
        ),
      ),
    );

    expect(find.text('スキルを宣言'), findsOneWidget);
    expect(find.textContaining('《マナアロー》'), findsOneWidget);
    expect(find.textContaining('成功率50%'), findsOneWidget);

    await tester.tap(find.text('宣言'));
    await tester.tap(find.text('取消'));

    expect(sent, ['?y', '?n']);
  });

  testWidgets('スキルの一覧には、自動の戦闘で使えないスキルを理由つきで出す（押しても何も送らない）', (tester) async {
    final sent = <String>[];
    final prompt = BattlePrompt.fromJson({
      'text': '使用するスキルを選択してください。',
      'kind': 'skills',
      'forMe': true,
      'choices': [
        {'value': '1', 'label': '斬撃'},
      ],
      'unavailable': [
        {'label': '頭突き', 'reason': '自動で処理できない内容：状態の効果を無視して攻撃する。'},
      ],
    });
    await tester.pumpWidget(
      _host(
        BattlePromptSheet(prompt: prompt, title: '', onAnswer: sent.add, onSendText: (_) {}),
      ),
    );

    expect(find.text('自動の戦闘では使えないスキル'), findsOneWidget);
    expect(find.textContaining('状態の効果を無視して攻撃する。'), findsOneWidget);
    await tester.tap(find.text('頭突き'), warnIfMissed: false);
    expect(sent, isEmpty);
    await tester.tap(find.text('斬撃'));
    expect(sent, ['?s 1']);
  });

  testWidgets('自動の戦闘で使えないスキルが無ければ、見出しも出さない', (tester) async {
    await tester.pumpWidget(
      _host(
        BattlePromptSheet(
          prompt: BattlePrompt.fromJson({'text': '選択', 'kind': 'skills'}),
          title: '',
          onAnswer: (_) {},
          onSendText: (_) {},
        ),
      ),
    );
    expect(find.text('自動の戦闘では使えないスキル'), findsNothing);
  });

  testWidgets('対象選択の窓は、選択肢を押すと ?s 番号 を返す', (tester) async {
    final sent = <String>[];
    const prompt = BattlePrompt(
      text: '対象を選択してください。',
      kind: 'target',
      choices: [
        BattleChoice(value: '1', label: 'チルピッピA'),
        BattleChoice(value: '2', label: 'チルピッピB'),
      ],
      buttons: [
        BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
      ],
    );
    await tester.pumpWidget(
      _host(
        BattlePromptSheet(
          prompt: prompt,
          title: prompt.heading,
          onAnswer: sent.add,
          onSendText: (_) {},
        ),
      ),
    );

    expect(find.text('対象選択'), findsOneWidget);
    await tester.tap(find.text('チルピッピB'));

    expect(sent, ['?s 2']);
  });

  test('案内の種類ごとに見出しが分かれ、同じ案内は同じ鍵になる', () {
    expect(const BattlePrompt(text: '', kind: 'other').heading, 'その他の処理');
    expect(const BattlePrompt(text: '', kind: 'execute').heading, '実行処理');
    expect(const BattlePrompt(text: '').heading, '今やること');

    const a = BattlePrompt(text: '同じ文', kind: 'target');
    const b = BattlePrompt(text: '同じ文', kind: 'other');
    expect(a.key == b.key, isFalse);
    expect(a.key, const BattlePrompt(text: '同じ文', kind: 'target').key);
  });

  testWidgets('結果は、見出しと獲得した品と、次の操作のボタンを出す', (tester) async {
    var closed = 0;
    const result = BattleResult(
      headline: 'エネミーを全て撃破しました。',
      loot: [BattleLoot(name: 'マナの石', count: 3)],
    );
    await tester.pumpWidget(
      _host(
        BattleResultCard(
          result: result,
          actions: [
            BattlePillButton(
              label: '次へ進む',
              style: 'primary',
              onTap: () => closed++,
            ),
          ],
        ),
      ),
    );

    expect(find.text('エネミーを全て撃破しました。'), findsOneWidget);
    expect(find.text('《マナの石》×3'), findsOneWidget);

    await tester.tap(find.text('次へ進む'));
    expect(closed, 1);
  });

  testWidgets('結果の窓は、入手を記録したときの表示も出す', (tester) async {
    const result = BattleResult(
      headline: 'エネミーを全て撃破しました。',
      loot: [BattleLoot(name: '人肉', count: 2)],
      records: ['?stg 素材 人肉 2\n【キャラクター】ゾルファ\n✥ページ1\n人肉×0 → 2', '?coin 12'],
    );
    await tester.pumpWidget(_host(const BattleResultCard(result: result)));

    expect(find.text('記録した内容'), findsOneWidget);
    expect(find.textContaining('?stg 素材 人肉 2'), findsOneWidget);
    expect(find.textContaining('人肉×0 → 2'), findsOneWidget);
    expect(find.textContaining('?coin 12'), findsOneWidget);
  });

  testWidgets('結果の窓は、記録待ちの入手と「入手を記録する」を出す', (tester) async {
    var opened = 0;
    const result = BattleResult(
      headline: 'エネミーを全て撃破しました。',
      loot: [BattleLoot(name: '人肉', count: 2)],
    );
    await tester.pumpWidget(
      _host(
        BattleResultCard(
          result: result,
          pending: const [PendingGain(item: '人肉', count: 2)],
          onFile: () => opened++,
        ),
      ),
    );
    // 獲得した品と同じなら、並べて繰り返さない
    expect(find.text('《人肉》×2'), findsOneWidget);
    expect(find.text('記録待ちの入手（まだ記録していません）'), findsNothing);
    expect(find.text('入手を記録する（記録先を選ぶ）'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        BattleResultCard(
          result: result,
          notes: const ['花檻：ボス討伐'],
          pending: const [PendingGain(item: '人肉', count: 5)],
          onFile: () => opened++,
        ),
      ),
    );

    expect(find.textContaining('花檻：ボス討伐'), findsOneWidget);
    expect(find.text('記録待ちの入手（まだ記録していません）'), findsOneWidget);
    expect(find.text('人肉×5'), findsOneWidget);
    await tester.tap(find.text('入手を記録する（記録先を選ぶ）'));
    expect(opened, 1);
  });

  testWidgets('獲得した品が無いときは、その旨を出す', (tester) async {
    await tester.pumpWidget(
      _host(const BattleResultCard(result: null)),
    );

    expect(find.text('戦闘が終わりました。'), findsOneWidget);
    expect(find.text('獲得した品はありません。'), findsOneWidget);
    expect(find.text('記録した内容'), findsNothing);
  });

  test('案内の種類と番号入力の要否、戦闘の結果を読み取る', () {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'resultPhase': true,
      'prompt': {
        'text': '>> 実行しますか？',
        'choices': [],
        'buttons': [
          {'label': '宣言', 'command': '?y', 'style': 'success'},
        ],
        'kind': 'execute',
        'typed': true,
      },
      'result': {
        'headline': 'エネミーを全て撃破しました。',
        'loot': [
          {'name': 'マナの石', 'count': 2},
        ],
      },
    });

    expect(status.prompt!.kind, 'execute');
    expect(status.prompt!.heading, '実行処理');
    expect(status.prompt!.typed, isTrue);
    expect(status.result!.headline, 'エネミーを全て撃破しました。');
    expect(status.result!.loot.single.name, 'マナの石');
    expect(status.result!.loot.single.count, 2);
  });

  test('結果や案内の種類が無い応答は、既定の値になる', () {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'prompt': {'text': '選んでください', 'choices': [], 'buttons': []},
    });

    expect(status.result, isNull);
    expect(status.prompt!.kind, 'choice');
    expect(status.prompt!.heading, '今やること');
    expect(status.prompt!.typed, isFalse);
  });

  test('自分宛ての案内だけ、自動で開く対象になる（宛先が無い応答は対象外）', () {
    BattleStatus withPrompt(Map<String, dynamic> extra) {
      return BattleStatus.fromJson({
        'inCombat': true,
        'started': true,
        'prompt': {
          'text': '選んでください',
          'choices': [],
          'buttons': [],
          ...extra,
        },
      });
    }

    expect(withPrompt({'forMe': true}).prompt!.forMe, isTrue);
    expect(withPrompt({'forMe': false}).prompt!.forMe, isFalse);
    expect(withPrompt({}).prompt!.forMe, isFalse);
    // 自分の操作の窓（Bot の案内が無いときの操作）は、自分の操作なので対象。
    expect(const BattlePrompt(text: '行動を選んでください。').forMe, isTrue);
  });

  test('スキルの詳細（detail）は読み取る。無い案内は空の詳細になる', () {
    final withDetail = BattlePrompt.fromJson({
      'text': 'ミルフィ\n>> 対象を選択してください。',
      'detail': '《マナアロー》\n効果：ダメージ',
    });
    final without = BattlePrompt.fromJson({'text': '選んでください'});

    expect(withDetail.detail, '《マナアロー》\n効果：ダメージ');
    expect(without.detail, '');
  });

  testWidgets('ほかの人宛ての案内は見るだけで、選択肢・ボタンを押しても何も送らない', (tester) async {
    final sent = <String>[];
    const prompt = BattlePrompt(
      text: 'チルピッピ\n>> 対象を選択してください。',
      kind: 'target',
      forMe: false,
      choices: [
        BattleChoice(value: '1', label: 'チルピッピA'),
      ],
      buttons: [
        BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
      ],
    );
    await tester.pumpWidget(
      _host(
        BattlePromptSheet(
          prompt: prompt,
          title: prompt.heading,
          readOnly: true,
          onAnswer: sent.add,
          onSendText: (_) {},
        ),
      ),
    );

    expect(find.textContaining('見るだけできます'), findsOneWidget);
    await tester.tap(find.text('チルピッピA'), warnIfMissed: false);
    await tester.tap(find.text('取消'), warnIfMissed: false);
    expect(sent, isEmpty);
  });

  testWidgets('スキルの詳細は、データと同じ囲みで出し、その下に案内と実行の操作を出す', (tester) async {
    const prompt = BattlePrompt(
      text: '>> 実行しますか？',
      kind: 'execute',
      detail: '《マナアロー》\n効果：ダメージ',
      buttons: [
        BattlePromptButton(label: '実行処理', command: '?y', style: 'success'),
      ],
    );
    await tester.pumpWidget(
      _host(
        BattlePromptSheet(
          prompt: prompt,
          title: prompt.heading,
          onAnswer: (_) {},
          onSendText: (_) {},
        ),
      ),
    );

    expect(find.byIcon(Icons.content_copy_rounded), findsOneWidget);
    expect(find.textContaining('マナアロー'), findsWidgets);
    // 見出しとボタンの両方に「実行処理」が出る
    expect(find.text('実行処理'), findsWidgets);
    expect(find.text('>> 実行しますか？'), findsOneWidget);
  });

  testWidgets('処理中は、選択肢とボタン・降参を押せない', (tester) async {
    final sent = <String>[];
    const prompt = BattlePrompt(
      text: '対象を選択してください。',
      kind: 'target',
      choices: [
        BattleChoice(value: '1', label: 'チルピッピA'),
        BattleChoice(value: '2', label: 'チルピッピB'),
      ],
      buttons: [
        BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
      ],
    );
    await tester.pumpWidget(
      _host(
        BattlePromptSheet(
          prompt: prompt,
          title: prompt.heading,
          busy: true,
          onAnswer: sent.add,
          onSendText: (_) {},
        ),
      ),
    );

    // 処理中の印は戦場の上の帯に出すので、窓の中には出さない。
    expect(find.textContaining('処理中です'), findsNothing);
    // 押せない項目は、押しても何も送らない。
    await tester.tap(find.text('チルピッピB'), warnIfMissed: false);
    await tester.tap(find.text('取消'), warnIfMissed: false);
    expect(sent, isEmpty);
    // 降参は下の欄だけ、打ち切りはメニューの緊急停止だけ（窓には同じものを並べない）
    expect(find.text('降参'), findsNothing);
    expect(find.text('緊急停止'), findsNothing);
  });

  testWidgets('処理中になっても、窓の高さは変わらない', (tester) async {
    const prompt = BattlePrompt(
      text: 'スキルの詳細。\n対象を選択してください。',
      kind: 'declare',
      choices: [
        BattleChoice(value: '1', label: 'チルピッピA'),
        BattleChoice(value: '2', label: 'チルピッピB'),
      ],
      buttons: [
        BattlePromptButton(label: '取消', command: '?n', style: 'danger'),
      ],
    );
    Widget sheet({required bool busy}) => _host(
      BattlePromptSheet(
        prompt: prompt,
        title: prompt.heading,
        busy: busy,
        onAnswer: (_) {},
        onSendText: (_) {},
      ),
    );

    await tester.pumpWidget(sheet(busy: false));
    final idle = tester.getSize(find.byType(BattlePromptSheet)).height;
    await tester.pumpWidget(sheet(busy: true));
    final busy = tester.getSize(find.byType(BattlePromptSheet)).height;
    expect(busy, idle);
  });

  test('「ドロップを再表示」は出さず、ほかの操作は残す', () {
    final prompt = BattlePrompt.fromJson({
      'text': '>> 次へ進んでください。',
      'choices': [],
      'buttons': [
        {'label': '次へ進む', 'command': '?y', 'style': 'primary'},
        {'label': 'ドロップを再表示', 'command': '?drop', 'style': 'secondary'},
        {'label': '終了', 'command': '?battle close', 'style': 'danger'},
      ],
      'kind': 'choice',
    });

    expect(prompt.buttons.map((b) => b.label), ['次へ進む', '終了']);
  });
}
