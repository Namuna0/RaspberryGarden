import '../models/player_record.dart';
import 'api_client.dart';

/// プレイヤー記録。ログイン中のキャラクターを登録しているプレイヤーのものを扱う。
class PlayerApi {
  const PlayerApi(this._api);

  final ApiClient _api;

  Future<PlayerRecord> record({required String me}) async =>
      PlayerRecord.fromJson(
        await _api.get('/api/player', query: {'me': me})
            as Map<String, dynamic>,
      );

  /// ユーザー名を決める。ログイン中のキャラクターが1つめの枠に入る。
  Future<PlayerRecord> create({
    required String appUserId,
    required String name,
  }) async => PlayerRecord.fromJson(
    await _api.post('/api/player/create', {
          'appUserId': appUserId,
          'name': name,
        })
        as Map<String, dynamic>,
  );

  /// 前からいる自分のキャラクターを追加する。パスワードのあるキャラクターは [password] が要る
  /// （無ければ ApiException の data に passwordRequired: true）。
  Future<PlayerRecord> addCharacter({
    required String appUserId,
    required String character,
    String password = '',
  }) async => PlayerRecord.fromJson(
    await _api.post('/api/player/character', {
          'appUserId': appUserId,
          'character': character,
          if (password.isNotEmpty) 'password': password,
        })
        as Map<String, dynamic>,
  );
}
