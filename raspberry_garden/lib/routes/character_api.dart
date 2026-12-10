import 'dart:convert';
import 'package:http/http.dart' as http;

/// 今ログインしているキャラクター（/api/character/current）。
class CurrentCharacter {
  const CurrentCharacter({required this.loggedIn, this.name});

  final bool loggedIn;
  final String? name;
}

/// キャラクターの表示用の文章（ステータス・装備・所有品など）。
class CharacterText {
  const CharacterText({required this.name, required this.text});

  final String name;
  final String text;
}

/// サーバーが返した案内（「ログインしてください」など）をそのまま表示するための例外。
class CharacterApiException implements Exception {
  CharacterApiException(this.message);

  final String message;

  @override
  String toString() => message;
}

String _messageOf(http.Response res) {
  try {
    final data = jsonDecode(res.body);
    if (data is Map && data['message'] is String) return data['message'] as String;
  } catch (_) {}
  return '通信に失敗しました（${res.statusCode}）';
}

Future<CurrentCharacter> fetchCurrentCharacter({
  required String baseUrl,
  required String apiKey,
  required String appUserId,
}) async {
  final uri = Uri.parse('$baseUrl/api/character/current').replace(queryParameters: {'me': appUserId});
  final res = await http.get(uri, headers: {'X-API-KEY': apiKey});
  if (res.statusCode != 200) throw CharacterApiException(_messageOf(res));
  final data = jsonDecode(res.body) as Map<String, dynamic>;
  return CurrentCharacter(loggedIn: data['loggedIn'] == true, name: data['name'] as String?);
}

/// キャラクター名でログインする。チャットには何も送らない。
Future<String> loginCharacter({
  required String baseUrl,
  required String apiKey,
  required String appUserId,
  required String name,
}) async {
  final res = await http.post(
    Uri.parse('$baseUrl/api/character/login'),
    headers: {'Content-Type': 'application/json', 'X-API-KEY': apiKey},
    body: jsonEncode({'appUserId': appUserId, 'name': name}),
  );
  if (res.statusCode != 200) throw CharacterApiException(_messageOf(res));
  final data = jsonDecode(res.body) as Map<String, dynamic>;
  return data['name']?.toString() ?? name;
}

/// path（例：/api/character/status）の文章を読む。page は所有品のページ（省略時は今のページ）。
Future<CharacterText> fetchCharacterText({
  required String baseUrl,
  required String apiKey,
  required String appUserId,
  required String path,
  int? page,
}) async {
  final uri = Uri.parse('$baseUrl$path').replace(queryParameters: {
    'me': appUserId,
    if (page != null) 'page': '$page',
  });
  final res = await http.get(uri, headers: {'X-API-KEY': apiKey});
  if (res.statusCode != 200) throw CharacterApiException(_messageOf(res));
  final data = jsonDecode(res.body) as Map<String, dynamic>;
  return CharacterText(
    name: data['name']?.toString() ?? '',
    text: data['text']?.toString() ?? '',
  );
}
