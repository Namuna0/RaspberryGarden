import '../models/character.dart';
import '../models/pending_gain.dart';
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

  /// 記録待ちの入手を、選んだ記録先（所有品のリスト。硬貨は「所持金」も）に記録する。
  /// サーバーがチャットの ?stg リスト名 アイテム名 個数 と同じ処理で記録し、その表示を返す。
  Future<GainRecordOutcome> recordGain({
    required String appUserId,
    required String item,
    required String list,
  }) async {
    final data = await _api.post('/api/character/gain', {'appUserId': appUserId, 'item': item, 'list': list})
        as Map<String, dynamic>;
    return GainRecordOutcome.fromJson(data);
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
