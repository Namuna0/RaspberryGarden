import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/api/database_api.dart';

void main() {
  ApiClient clientWith(http.Client httpClient) => ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: httpClient,
      );

  test('GET は合言葉（X-API-KEY）を付けて、JSON を返す', () async {
    late http.Request sent;
    final api = clientWith(MockClient((req) async {
      sent = req;
      return _json({'name': 'ホール'}, 200);
    }));

    final data = await api.get('/api/discord/channel');

    expect(data, {'name': 'ホール'});
    expect(sent.headers['X-API-KEY'], 'KEY');
    expect(sent.url.toString(), 'https://example.test/api/discord/channel');
  });

  test('クエリは URL に入る', () async {
    late Uri url;
    final api = clientWith(MockClient((req) async {
      url = req.url;
      return http.Response('[]', 200);
    }));

    await api.get('/api/database/suggest', query: {'q': 'マナ'});

    expect(url.path, '/api/database/suggest');
    expect(url.queryParameters['q'], 'マナ');
  });

  test('POST は JSON を送る', () async {
    late http.Request sent;
    final api = clientWith(MockClient((req) async {
      sent = req;
      return _json({"ok": true}, 200);
    }));

    await api.post('/api/discord/send', {'message': 'やあ', 'appUserId': 'me'});

    expect(sent.method, 'POST');
    expect(sent.headers['Content-Type'], 'application/json');
    expect(jsonDecode(sent.body), {'message': 'やあ', 'appUserId': 'me'});
  });

  test('失敗のとき、サーバーの message をそのまま使う', () async {
    final api = clientWith(MockClient((_) async {
      return _json({'message': 'ログインしてください。'}, 409);
    }));

    await expectLater(
      api.get('/api/character/status'),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', 'ログインしてください。')
          .having((e) => e.statusCode, 'statusCode', 409)),
    );
  });

  test('失敗で message が無いときは、通信の失敗として文章を作る', () async {
    final api = clientWith(MockClient((_) async => http.Response('<html>', 500)));

    await expectLater(
      api.get('/api/battle/status'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', '通信に失敗しました（500）')),
    );
  });

  test('キー違い・窓口が無い・サーバー停止は、何を確かめればよいかを伝える', () async {
    for (final (status, head) in [
      (401, '接続のキーが合いません（401）'),
      (404, 'サーバーがこの機能に対応していません（404）'),
      (502, 'サーバーが動いていないか、起動中です（502）'),
      (503, 'サーバーが動いていないか、起動中です（503）'),
    ]) {
      final api = clientWith(MockClient((_) async => http.Response('Unauthorized', status)));
      await expectLater(
        api.get('/api/battle/status'),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', startsWith(head))
            .having((e) => e.statusCode, 'statusCode', status)),
      );
    }
  });

  test('返事が来ないときは、待ち続けずに失敗として知らせる', () async {
    final api = ApiClient(
      baseUrl: 'https://example.test',
      apiKey: 'KEY',
      httpClient: MockClient((_) => Completer<http.Response>().future),
      timeout: const Duration(milliseconds: 20),
    );

    await expectLater(
      api.get('/api/battle/status'),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', contains('返事がありません'))
          .having((e) => e.statusCode, 'statusCode', isNull)),
    );
  });

  test('つながらないときは、接続先を見せない文章で知らせる', () async {
    final api = clientWith(MockClient((req) async {
      throw http.ClientException('Failed host lookup: secret.example', req.url);
    }));

    await expectLater(
      api.post('/api/discord/send', {'message': 'やあ', 'appUserId': 'me'}),
      throwsA(isA<ApiException>()
          .having((e) => e.message, 'message', contains('接続できませんでした'))
          .having((e) => e.toString(), 'toString', isNot(contains('example')))
          .having((e) => e.statusCode, 'statusCode', isNull)),
    );
  });

  test('成功の返事が JSON として読めないときは、読めなかったことを知らせる', () async {
    final api = clientWith(MockClient((_) async => http.Response('<html>', 200)));

    await expectLater(
      api.get('/api/battle/status'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'サーバーの返事を読めませんでした。')),
    );
  });

  test('データ検索で 404 のときは null（見つからない）を返す', () async {
    final api = clientWith(MockClient((_) async {
      return _json({'message': 'not found'}, 404);
    }));

    final text = await DatabaseApi(api).text('ない名前');

    expect(text, isNull);
  });

  test('データ検索で 404 以外の失敗は、例外のまま伝える', () async {
    final api = clientWith(MockClient((_) async => http.Response('', 500)));

    await expectLater(DatabaseApi(api).text('マナアロー'), throwsA(isA<ApiException>()));
  });
}

/// 日本語を含む JSON を、UTF-8 の本文として返す（実際の Bot と同じ形）。
http.Response _json(Object data, int status) => http.Response.bytes(
      utf8.encode(jsonEncode(data)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
