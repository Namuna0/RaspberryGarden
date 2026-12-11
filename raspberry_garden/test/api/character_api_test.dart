import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/api/character_api.dart';

void main() {
  test('装備の設定は、利用者 ID と一緒に /api/character/command へ送る', () async {
    late http.Request sent;
    final api = ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((req) async {
        sent = req;
        return http.Response(
          jsonEncode({'ok': true}),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    await CharacterApi(api).command(message: '?set eqppage 2', appUserId: 'U1');

    expect(sent.method, 'POST');
    expect(sent.url.path, '/api/character/command');
    expect(sent.headers['X-API-KEY'], 'KEY');
    expect(jsonDecode(sent.body), {
      'message': '?set eqppage 2',
      'appUserId': 'U1',
    });
  });
}
