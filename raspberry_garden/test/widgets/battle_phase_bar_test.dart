import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/battle_status.dart';
import 'package:raspberry_garden/widgets/battle/battle_phase_bar.dart';

Widget _host(BattleStatus status) => MaterialApp(
  home: Scaffold(body: BattlePhaseBar(status: status)),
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
}
