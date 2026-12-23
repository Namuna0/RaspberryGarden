import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:raspberry_garden/api/api_client.dart';
import 'package:raspberry_garden/pages/farm_record_page.dart';
import 'package:raspberry_garden/session/app_session.dart';
import 'package:raspberry_garden/widgets/character/character_login_form.dart';
import 'package:raspberry_garden/widgets/character/farm_record_sheet.dart';

const _farm = {
  'name': 'ロロギナ農場',
  'barn': '簡素な掘立小屋',
  'placed': '《プランター》',
  'lot': '2/2',
  'crop': '6/6',
  'crops': 'ミステリーパンプキンの種×3\nソワンカの種×3',
  'pasture': '',
  'livestock': '',
};
const _empty = {'name': 'ベレネー高原'};

Widget _page(http.Response Function(http.Request) respond) => MaterialApp(
  home: FarmRecordPage(
    title: 'キャラクター記録',
    icon: Icons.person_rounded,
    session: AppSession(
      api: ApiClient(
        baseUrl: 'https://example.test',
        apiKey: 'KEY',
        httpClient: MockClient((req) async => respond(req)),
      ),
      userId: 'U1',
    ),
  ),
);

http.Response _json(Object? data, {int status = 200}) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  testWidgets('農地ごとの記録を出し、まだ書いていない農地はその旨を出す', (tester) async {
    await tester.pumpWidget(
      _page(
        (_) => _json({
          'name': 'ゾルファ',
          'message': '',
          'farms': [_farm, _empty],
        }),
      ),
    );
    await tester.pumpAndSettle();
    for (final text in [
      'ゾルファ',
      'ロロギナ農場',
      '簡素な掘立小屋',
      '《プランター》',
      '2/2',
      '6/6',
      'ミステリーパンプキンの種×3',
      'ソワンカの種×3',
      'ベレネー高原',
      'まだ記録がありません',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('書き直して送り、結果を窓で見せる。断られたら書いた内容を残す', (tester) async {
    final posted = <Map<String, dynamic>>[];
    var ok = false;
    var reads = 0;
    await tester.pumpWidget(
      _page((req) {
        expect(req.url.path, '/api/character/farm');
        if (req.method == 'GET') {
          reads++;
          return _json({
            'name': 'ゾルファ',
            'farms': [_farm],
          });
        }
        posted.add(jsonDecode(req.body) as Map<String, dynamic>);
        return _json({
          'ok': ok,
          'message': ok ? '' : '敷地の数が正しくありません。',
          'record': ok ? '●ロロギナ農場' : '',
        });
      }),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('ロロギナ農場の記録を書く'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('farm-record-敷地')), '9/2');
    Future<void> save() async {
      await tester.ensureVisible(find.text('記録する'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('記録する'));
      await tester.pumpAndSettle();
    }

    await save();
    expect(find.text('農地記録：できませんでした'), findsOneWidget);
    expect(find.text('敷地の数が正しくありません。'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.byType(FarmRecordSheet), findsOneWidget);
    expect(find.text('9/2'), findsOneWidget);
    expect(reads, 1);

    ok = true;
    await tester.enterText(find.byKey(const ValueKey('farm-record-敷地')), '1/2');
    await save();
    expect(find.text('農地記録：できました'), findsOneWidget);
    await tester.tap(find.text('閉じる'));
    await tester.pumpAndSettle();
    expect(find.byType(FarmRecordSheet), findsNothing);
    expect(reads, 2);
    expect(posted.last, {
      'appUserId': 'U1',
      'text':
          '●ロロギナ農場\n【納屋】簡素な掘立小屋\n【設置アイテム】《プランター》\n【敷地】1/2\n'
          '【栽培スペース】6/6\nミステリーパンプキンの種×3\nソワンカの種×3\n【養牧スペース】',
    });
  });

  testWidgets('表がまだ無いときは案内を出し、未ログインならログインの入力を出す', (tester) async {
    await tester.pumpWidget(
      _page(
        (_) =>
            _json({'name': 'ゾルファ', 'message': '農地記録の表がまだありません', 'farms': []}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('農地記録の表がまだありません'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      _page((_) => _json({'message': 'ログインしてください。'}, status: 409)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(CharacterLoginCard), findsOneWidget);
  });
}
