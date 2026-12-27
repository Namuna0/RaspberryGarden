import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/api/battle_api.dart';

void main() {
  /// [run] で送った問い合わせと本文を集める。
  Future<List<Map<String, dynamic>>> sent(
    Future<void> Function(BattleApi battle) run,
  ) async {
    final found = <Map<String, dynamic>>[];
    final api = ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        found.add({
          ...req.url.queryParameters,
          if (req.body.isNotEmpty)
            ...jsonDecode(req.body) as Map<String, dynamic>,
        });
        return http.Response('{"inCombat":false,"status":"done"}', 200);
      }),
    );
    await run(BattleApi(api));
    return found;
  }

  Future<void> all(BattleApi battle) async {
    await battle.status(me: 'U1');
    await battle.command(command: '?y', appUserId: 'U1');
    await battle.wipe(appUserId: 'U1');
    await battle.close(appUserId: 'U1');
    await battle.declare(BattleDeclareRequest(), appUserId: 'U1');
  }

  test('冒険の画面の中の戦闘では、自分が参加している戦闘だけを扱うことを、どの操作でも伝える', () async {
    final requests = await sent((battle) => all(battle.inAdventure));
    expect(requests, hasLength(5));
    expect(requests.first['adventure'], 'true');
    expect(requests.skip(1).every((r) => r['adventure'] == true), isTrue);
  });

  test('バトルの画面では、今まで通り送る', () async {
    final requests = await sent(all);
    expect(requests, hasLength(5));
    expect(requests.any((r) => r.containsKey('adventure')), isFalse);
  });
}
