import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../utils/discord_text.dart';

/// Bot の API が失敗したときの例外。message はそのまま利用者に見せてよい文章。
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.data,
    this.noReply = false,
  });

  final String message;

  /// 待つ上限までに返事が来なかった（サーバーでは処理が終わっていることもある）。
  final bool noReply;

  /// サーバーが返した状態の番号。つながらなかった・返事が無かったときは null。
  final int? statusCode;

  /// サーバーが失敗と一緒に返した JSON（記録できたところまでの内容など）。無ければ null。
  final Map<String, dynamic>? data;

  @override
  String toString() => message;
}

/// 失敗を利用者に知らせる文章。Bot の API の失敗は理由（message）を添える。
/// それ以外（想定していない失敗）は、中身を画面に出さず、見出しだけにする。
String failureText(String head, Object error) =>
    error is ApiException ? '$head: ${error.message}' : head;

/// 送ると、ログイン中のキャラクターが替わる発言か（チャットの ?login）。
bool isLoginCommand(String message) => message.trimLeft().startsWith('?login');

/// Bot の HTTP API を呼ぶ窓口。接続先と合言葉（X-API-KEY）はここにだけ置く。
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.apiKey,
    http.Client? httpClient,
    this.timeout = const Duration(seconds: 30),
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final String apiKey;

  /// 返事を待つ上限。過ぎたら失敗として知らせる（つながったまま返事が来ないときに、待ち続けない）。
  final Duration timeout;

  final http.Client _http;

  /// 送った要求の通し番号と、まだ返事を待っているもの（番号 → 宛先）。
  int _sent = 0;
  final _waiting = <int, String>{};

  /// 宛先ごとの、最後に返事が来た（または失敗した）要求の番号。
  final _answered = <String, int>{};

  /// 今までに送った要求の印。[busySince] に渡す。
  int get mark => _sent;

  /// [mark] のあとに送った要求の中に、まだ返事を待っているものがあるか。
  /// 同じ宛先に [mark] のあとで一度返事が来ていれば、数秒ごとの読み直しなので数えない。
  bool busySince(int mark) => _waiting.entries.any(
    (e) => e.key > mark && (_answered[e.value] ?? 0) <= mark,
  );

  /// 宛先ごとの、最後に失敗した要求の番号。そのあと成功すれば消す。
  final _failed = <String, int>{};

  /// [mark] のあとに送った要求が、どれも返事を受け取り、失敗したままのものも無いか（中身を読み終えているか）。
  bool readSince(int mark) =>
      !busySince(mark) && !_failed.values.any((id) => id > mark);

  /// ログイン中のキャラクターが最後に替わったときの印。これより前の [mark] で読んだものは、前のキャラクターのもの。
  int get switchedAt => _switchedAt;
  int _switchedAt = 0;

  /// 先に読み始めた GET（宛先 → 送った時刻と返事）。
  final _prepared = <String, (DateTime, Future<http.Response>)>{};
  bool _preparing = false;

  /// 先に読んだ返事を取っておく時間。過ぎたら古いので使わず、読み直す。
  static const _preparedLife = Duration(seconds: 10);

  /// これから要るものを、先に読み始める。[load] の中で頼んだ GET は、送るだけで中身は渡さない。
  /// あとで同じ GET を頼んだところが、その返事を1回だけ受け取る（もう一度は送らない）。
  /// 途中で何かを送ったら（POST）、結果が変わるので捨てる。
  void prepare(void Function() load) {
    _preparing = true;
    try {
      load();
    } finally {
      _preparing = false;
    }
  }

  /// 先に読み始めた返事を取り出す。無いか、古ければ null。
  Future<http.Response>? _takePrepared(String target) {
    final known = _prepared.remove(target);
    if (known == null) return null;
    final (at, response) = known;
    return DateTime.now().difference(at) < _preparedLife ? response : null;
  }

  /// [query] の値は文字列か、同じ名前で繰り返して送る文字列の並び。
  Uri _uri(String path, [Map<String, Object>? query]) {
    final uri = Uri.parse('$baseUrl$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Map<String, String> get _headers => {'X-API-KEY': apiKey};

  /// GET して、JSON を読んで返す。
  /// [timeout] を渡すと、その要求だけ返事を待つ上限を変える（量の多い読み込みなど）。
  /// [seen] は、前に受け取った返事の印（tag）。中身が変わっていなければ、サーバーは {"same": true} だけを返す。
  Future<Object?> get(
    String path, {
    Map<String, Object>? query,
    Duration? timeout,
    String seen = '',
  }) async {
    final uri = _uri(path, query);
    if (_preparing) {
      _prepared['$uri'] = (
        DateTime.now(),
        _http.get(uri, headers: _headers)..ignore(),
      );
      // 返事は、あとで同じ GET を頼んだところが読む
      return Completer<Object?>().future;
    }
    final res = await _send(
      '$uri',
      () =>
          _takePrepared('$uri') ??
          _http.get(
            uri,
            headers: {..._headers, if (seen.isNotEmpty) 'X-Seen': seen},
          ),
      timeout,
    );
    return _decode(res);
  }

  /// JSON を POST して、JSON を読んで返す。
  /// [timeout] を渡すと、その要求だけ返事を待つ上限を変える（時間のかかる登録など）。
  /// [switchesCharacter] は、ログイン中のキャラクターが替わるもの（ログインなど）。
  Future<Object?> post(
    String path,
    Map<String, Object?> body, {
    Duration? timeout,
    bool switchesCharacter = false,
  }) async {
    _prepared.clear();
    try {
      final res = await _send(
        path,
        () => _http.post(
          _uri(path),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        ),
        timeout,
      );
      return _decode(res);
    } finally {
      // 返事を待つあいだに先に読み始めたものも、送った結果が入っていないことがある
      _prepared.clear();
      if (switchesCharacter) _switchedAt = ++_sent;
    }
  }

  /// 今までに頼まれた発言を、すべて送り終えるまで。
  Future<void> _spoken = Future.value();

  /// 発言（コマンドも同じ）を送る。[body] の message が発言の文章。
  /// 前の発言を送り終えてから次を送る（返事を待たずに続けて打っても、打った順に届くように）。
  Future<void> speak(String path, Map<String, Object?> body) {
    final sent = _spoken.then(
      (_) => post(
        path,
        body,
        switchesCharacter: isLoginCommand('${body['message']}'),
      ),
    );
    // 前の発言が送れなくても、次は送る
    _spoken = sent.then<void>((_) {}, onError: (Object _) {});
    return sent;
  }

  /// 要求を送る。つながらない・返事が来ないときは、利用者に見せてよい文章の ApiException にする
  /// （元の例外には接続先の URL などが入っているので、そのまま画面に出さない）。
  Future<http.Response> _send(
    String target,
    Future<http.Response> Function() request, [
    Duration? wait,
  ]) async {
    final id = ++_sent;
    _waiting[id] = target;
    var ok = false;
    try {
      final res = await request().timeout(wait ?? timeout);
      ok = res.statusCode == 200;
      return res;
    } on TimeoutException {
      throw const ApiException(
        'サーバーからの返事がありません。時間をおいて、もう一度お試しください。',
        noReply: true,
      );
    } catch (e) {
      debugPrint('api transport error: $e');
      throw const ApiException('サーバーに接続できませんでした。通信の状態を確かめてください。');
    } finally {
      _waiting.remove(id);
      if (id > (_answered[target] ?? 0)) _answered[target] = id;
      ok ? _failed.remove(target) : _failed[target] = id;
    }
  }

  Object? _decode(http.Response res) {
    if (res.statusCode != 200) {
      throw ApiException(
        appText(_messageOf(res)),
        statusCode: res.statusCode,
        data: _dataOf(res),
      );
    }
    try {
      final text = _textOf(res);
      return text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      throw ApiException('サーバーの返事を読めませんでした。', statusCode: res.statusCode);
    }
  }
}

/// 本文は常に UTF-8 として読む（ヘッダーの charset に頼らない）。
String _textOf(http.Response res) => utf8.decode(res.bodyBytes);

/// 失敗の返事の JSON（オブジェクトでなければ null）。
Map<String, dynamic>? _dataOf(http.Response res) {
  try {
    final data = jsonDecode(_textOf(res));
    if (data is Map<String, dynamic>) return data;
  } catch (_) {}
  return null;
}

/// サーバーが {"message": "..."} を返していれば、それを使う。無ければ通信の失敗として文章を作る。
String _messageOf(http.Response res) {
  try {
    final data = jsonDecode(_textOf(res));
    if (data is Map && data['message'] is String)
      return data['message'] as String;
  } catch (_) {}
  return switch (res.statusCode) {
    // サーバーの APP_API_KEY と、ビルドのときに --dart-define で渡した APP_API_KEY が違う。
    401 =>
      '接続のキーが合いません（401）。アプリのビルドに使った APP_API_KEY と、サーバーの APP_API_KEY を確かめてください。',
    // 古いサーバーで、アプリの新しい機能の窓口がまだ無い。
    404 => 'サーバーがこの機能に対応していません（404）。サーバー（Bot）を最新にしてください。',
    502 ||
    503 ||
    504 => 'サーバーが動いていないか、起動中です（${res.statusCode}）。時間をおいて、もう一度お試しください。',
    _ => '通信に失敗しました（${res.statusCode}）',
  };
}
