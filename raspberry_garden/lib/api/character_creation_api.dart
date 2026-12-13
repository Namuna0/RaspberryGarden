import '../models/character_creation.dart';
import 'api_client.dart';

/// キャラクター作成：種族・クラス・ライフパスの一覧と、新しいキャラクターの登録。
class CharacterCreationApi {
  const CharacterCreationApi(this._api);

  final ApiClient _api;

  Future<CreationData> data() async {
    final json =
        await _api.get('/api/character/creation-data') as Map<String, dynamic>;
    return CreationData.fromJson(json);
  }

  /// 登録して、登録したキャラクターの名前を返す（そのキャラクターでログインした状態になる）。
  /// 同じ名前のキャラクターがもういるときは、Bot が断る（ApiException の statusCode が 409）。
  Future<String> create(Map<String, Object?> request) async {
    final json =
        await _api.post('/api/character/create', request)
            as Map<String, dynamic>;
    return json['name']?.toString() ?? request['name'].toString();
  }
}
