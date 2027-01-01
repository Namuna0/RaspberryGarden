import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_phase_bar.dart';

Widget _host(BattleStatus status, {bool busy = false}) => MaterialApp(
  home: Scaffold(body: BattlePhaseBar(status: status, busy: busy)),
);

Map<String, dynamic> _actor(String id, String name) => {
  'id': id,
  'name': name,
  'team': '味方',
  'isNpc': false,
  'mine': true,
  'state': '行動前',
  'act': 1,
  'resources': <Object>[],
  'buffs': <Object>[],
};

void main() {
  testWidgets('知らせやターンの印が増えても、帯の高さは変わらない', (tester) async {
    final heights = <double>[];
    for (final json in <Map<String, dynamic>>[
      {'phaseName': 'エンカウントフェーズ', 'phase': 'Encounter'},
      {
        'phaseName': 'メインフェーズ',
        'phase': 'Action',
        'turn': 1,
        'activeTeam': '味方',
        'latestNotice': null,
        'lastEventSeq': 1,
        'events': [
          {'seq': 1, 'kind': 'phase', 'actorId': '', 'actor': '', 'text': '敵のターン'},
        ],
      },
    ]) {
      await tester.pumpWidget(
        _host(
          BattleStatus.fromJson({
            'inCombat': true,
            'started': true,
            'actors': [_actor('a1', 'ミルフィ')],
            ...json,
          }),
        ),
      );
      await tester.pump(const Duration(seconds: 1));
      heights.add(tester.getSize(find.byType(BattlePhaseBar)).height);
    }
    expect(heights.toSet(), hasLength(1));
  });

  testWidgets('処理中は3段目に処理中の印を出し、今の番は隠す。帯の高さは変わらない', (tester) async {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'phaseName': 'メインフェーズ',
      'phase': 'Action',
      'turn': 1,
      'activeTeam': '味方',
      'turnHolder': 'a1',
      'actors': [_actor('a1', 'ミルフィ')],
    });
    await tester.pumpWidget(_host(status));
    final idle = tester.getSize(find.byType(BattlePhaseBar)).height;
    expect(find.text('今の番：ミルフィ'), findsOneWidget);
    expect(find.textContaining('処理中です'), findsNothing);

    await tester.pumpWidget(_host(status, busy: true));
    final busy = tester.getSize(find.byType(BattlePhaseBar)).height;
    expect(find.textContaining('処理中です'), findsOneWidget);
    expect(find.text('今の番：ミルフィ'), findsNothing);
    expect(busy, idle);
  });

  testWidgets('フェーズ・ターン・どちらの番か・進行・直近の知らせ・今の番を出す', (tester) async {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'phaseName': 'スタンバイフェーズ',
      'phase': 'Standby',
      'turn': 2,
      'activeTeam': '敵',
      'progress': '進行：2/5',
      'turnHolder': 'a1',
      'actors': [_actor('a1', 'ミルフィ')],
      'events': [
        {
          'seq': 7,
          'kind': 'phase',
          'actorId': '',
          'actor': '',
          'skill': '',
          'ok': null,
          'text': '敵のスタンバイフェーズに移行しました',
        },
      ],
    });
    await tester.pumpWidget(_host(status));

    expect(find.text('スタンバイフェーズ'), findsOneWidget);
    expect(find.text('ターン 2'), findsOneWidget);
    expect(find.text('敵の番'), findsOneWidget);
    expect(find.text('敵のスタンバイフェーズに移行しました'), findsOneWidget);
    expect(find.text('今の番：ミルフィ'), findsOneWidget);
    expect(find.text('進行：2/5'), findsOneWidget);
  });

  testWidgets('結果の段階では、番や行動できる人は出さずリザルトフェーズだけ出す', (tester) async {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'resultPhase': true,
      'phaseName': 'リザルトフェーズ',
      'phase': 'End',
      'turn': 3,
      'activeTeam': '味方',
      'progress': '進行：5/5',
      'turnHolder': 'a1',
      'actionable': ['ミルフィ'],
      'actors': [_actor('a1', 'ミルフィ')],
    });
    await tester.pumpWidget(_host(status));

    expect(find.text('リザルトフェーズ'), findsOneWidget);
    expect(find.text('味方の番'), findsNothing);
    expect(find.textContaining('今の番'), findsNothing);
    expect(find.textContaining('行動できる人'), findsNothing);
  });

  testWidgets('エンカウントフェーズは、まだターンも番も無いのでターンと番の印を出さず、行動できる人を出す', (tester) async {
    final status = BattleStatus.fromJson({
      'inCombat': true,
      'started': true,
      'phaseName': 'エンカウントフェーズ',
      'phase': 'Encounter',
      'turn': 0,
      'activeTeam': '',
      'actionable': ['ミルフィ', 'ロス'],
    });
    await tester.pumpWidget(_host(status));

    expect(find.text('エンカウントフェーズ'), findsOneWidget);
    expect(find.textContaining('ターン'), findsNothing);
    expect(find.textContaining('の番'), findsNothing);
    expect(find.text('行動できる人：ミルフィ、ロス'), findsOneWidget);
  });

  testWidgets('スマホの幅でも、フェーズの名前を途中で切らない', (tester) async {
    // 幅が本物と同じになるように、アプリの字体で測る
    final font = FontLoader('ZenMaruGothic')
      ..addFont(rootBundle.load('assets/fonts/ZenMaruGothic-Bold.ttf'));
    await tester.runAsync(font.load);
    tester.view.physicalSize = const Size(366, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(fontFamily: 'ZenMaruGothic'),
        home: Scaffold(
          body: BattlePhaseBar(
            status: BattleStatus.fromJson({
              'inCombat': true,
              'started': true,
              'phaseName': 'メインフェーズ',
              'phase': 'Action',
              'turn': 1,
              'activeTeam': '味方',
              'progress': '進行：5/5',
              'actors': [_actor('a1', 'ミルフィ')],
            }),
          ),
        ),
      ),
    );
    final name = tester.renderObject<RenderParagraph>(find.text('メインフェーズ'));
    expect(name.didExceedMaxLines, isFalse);
    expect(
      name.size.width,
      greaterThanOrEqualTo(name.getMaxIntrinsicWidth(double.infinity) - 0.5),
    );
  });
}
