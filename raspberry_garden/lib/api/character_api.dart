import '../models/character.dart';
import 'api_client.dart';

/// キャラクターの確認・ログイン・表示。チャットは使わず、アプリから直接呼ぶ。
class CharacterApi {
  const CharacterApi(this._api);

  final ApiClient _api;

  Future<CurrentCharacter> current({required String me}) async {
    final data = await _api.get('/api/character/current', query: {'me': me}) as Map<String, dynamic>;
    return CurrentCharacter.fromJson(data);
  }

  /// キャラクター名でログインし、ログインしたキャラクターの名前を返す。
  Future<String> login({required String appUserId, required String name}) async {
    final data = await _api.post('/api/character/login', {'appUserId': appUserId, 'name': name})
        as Map<String, dynamic>;
    return data['name']?.toString() ?? name;
  }

  /// 顔アイコンを保存する（url が空なら消す）。保存した URL（消したら null）を返す。チャットには何も出ない。
  Future<String?> setIcon({required String appUserId, required String url}) async {
    final data = await _api.post('/api/character/icon', {'appUserId': appUserId, 'url': url})
        as Map<String, dynamic>;
    final saved = data['iconUrl'];
    return saved is String && saved.isNotEmpty ? saved : null;
  }

  /// 装備の設定（?set eqppage・?set eqp など）を送る。結果の案内はいつものチャットに出る。
  Future<void> command({required String message, required String appUserId}) async {
    await _api.post('/api/character/command', {'message': message, 'appUserId': appUserId});
  }

  /// path（/api/character/status など）の文章。page は所有品のページ（省略時は今のページ）。
  Future<CharacterText> text({required String path, required String me, int? page}) async {
    final data = await _api.get(path, query: {
      'me': me,
      if (page != null) 'page': '$page',
    }) as Map<String, dynamic>;
    return CharacterText.fromJson(data);
  }
}
