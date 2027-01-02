import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/adventure_api.dart';
import 'package:raspberry_garden/api/adventure_menu.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/models/adventure_status.dart';

/// 中身が変わっていなければ {"same": true} だけを返すサーバー。[body] が今の中身。
AdventureApi _server(
  Map<String, Object?> Function() body,
  List<String?> seen,
) => AdventureApi(
  ApiClient(
    baseUrl: 'http://bot.test',
    apiKey: 'key',
    httpClient: MockClient((request) async {
      final sent = request.headers['X-Seen'];
      seen.add(sent);
      final data = body();
      return http.Response.bytes(
        utf8.encode(
          jsonEncode(
            sent != null && sent == data['tag'] ? {'same': true} : data,
          ),
        ),
        200,
      );
    }),
  ),
);

void main() {
  test('変わっていないエリアの状態は、前に読んだものをそのまま使う', () async {
    var tag = 'A1';
    final seen = <String?>[];
    final api = _server(
      () => {
        'name': 'ミルフィ',
        'area': {'name': 'ラズベリア'},
        'tag': tag,
      },
      seen,
    );
    final first = await api.status(me: 'U1');
    final second = await api.status(me: 'U1', last: first);
    expect(second, same(first));
    expect(second.sameAs(first), isTrue);
    tag = 'A2';
    final third = await api.status(me: 'U1', last: second);
    expect(third, isNot(same(first)));
    expect(third.sameAs(first), isFalse);
    expect(seen, [null, 'A1', 'A1']);
  });

  test('印を付けないサーバーには、印を送らない', () async {
    final seen = <String?>[];
    final api = _server(
      () => {
        'name': 'ミルフィ',
        'area': {'name': 'ラズベリア'},
      },
      seen,
    );
    final first = await api.status(me: 'U1');
    final second = await api.status(me: 'U1', last: first);
    expect(second.sameAs(first), isTrue);
    expect(seen, [null, null]);
  });

  test('変わっていない記録は、前に読んだものをそのまま使う', () async {
    final api = _server(
      () => {'channel': 'ラズベリア', 'messages': <Object>[], 'tag': 'L1'},
      [],
    );
    final first = await api.log(me: 'U1');
    expect(await api.log(me: 'U1', last: first), same(first));
  });

  group('宣言できることの並び', () {
    const area = AdventureArea(
      name: 'ラズベリア',
      facilities: [
        AdventureFacility(name: '酒場宿', actions: ['宿泊']),
      ],
    );
    const choices = AdventureChoices(
      choices: [
        AdventureDeclaration(label: '宿泊・酒場宿', area: true),
        AdventureDeclaration(label: '進行・ラズベリア', area: true),
        AdventureDeclaration(label: '移動・港・ルケルケ島', area: true),
        AdventureDeclaration(label: '調理', kind: 'recipe', books: ['森の本']),
      ],
      unavailable: {'クエスト納品・お使い': '足りません。'},
    );
    final menu = AdventureMenu(choices, area);

    test('施設のボタンで扱うものと移動は、枠に出さない', () {
      expect(
        [
          for (final g in menu.groups)
            for (final c in g.choices) '${g.title}：${c.title}',
        ],
        ['進行：ラズベリア', 'レシピ：《森の本》'],
      );
      expect(menu.offered('酒場宿', '宿泊').single.value, '宿泊・酒場宿');
      expect(menu.waitingQuests.single.name, 'お使い');
    });

    test('同じ一覧と同じエリアのあいだだけ、使い続ける', () {
      expect(menu.groups, same(menu.groups));
      expect(menu.isFor(choices, area), isTrue);
      expect(menu.isFor(choices, AdventureArea(name: area.name)), isFalse);
    });
  });
}
