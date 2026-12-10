import 'dart:convert';

import 'package:http/http.dart' as http;

/// Bot の API が失敗したときの例外。message はそのまま利用者に見せてよい文章。
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Bot の HTTP API を呼ぶ窓口。接続先と合言葉（X-API-KEY）はここにだけ置く。
class ApiClient {
  ApiClient({
    required this.baseUrl,
    required this.apiKey,
    http.Client? httpClient,
  }) : _http = httpClient ?? http.Client();

  final String baseUrl;
  final String apiKey;
  final http.Client _http;

  Uri _uri(String path, [Map<String, String>? query]) {
    final uri = Uri.parse('$baseUrl$path');
    return query == null ? uri : uri.replace(queryParameters: query);
  }

  Map<String, String> get _headers => {'X-API-KEY': apiKey};

  /// GET して、JSON を読んで返す。
  Future<Object?> get(String path, {Map<String, String>? query}) async {
    final res = await _http.get(_uri(path, query), headers: _headers);
    return _decode(res);
  }

  /// JSON を POST して、JSON を読んで返す。
  Future<Object?> post(String path, Map<String, Object?> body) async {
    final res = await _http.post(
      _uri(path),
      headers: {..._headers, 'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    return _decode(res);
  }

  Object? _decode(http.Response res) {
    if (res.statusCode != 200) {
      throw ApiException(_messageOf(res), statusCode: res.statusCode);
    }
    final text = _textOf(res);
    return text.isEmpty ? null : jsonDecode(text);
  }
}

/// 本文は常に UTF-8 として読む（ヘッダーの charset に頼らない）。
String _textOf(http.Response res) => utf8.decode(res.bodyBytes);

/// サーバーが {"message": "..."} を返していれば、それを使う。無ければ通信の失敗として文章を作る。
String _messageOf(http.Response res) {
  try {
    final data = jsonDecode(_textOf(res));
    if (data is Map && data['message'] is String) return data['message'] as String;
  } catch (_) {}
  return '通信に失敗しました（${res.statusCode}）';
}
