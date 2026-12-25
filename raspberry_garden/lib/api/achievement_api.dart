import '../models/achievement.dart';
import '../models/character_growth.dart';
import 'api_client.dart';

/// アチーブメントの一覧と、報酬の受け取り。
class AchievementApi {
  const AchievementApi(this._api);

  final ApiClient _api;

  /// 一覧。今のキャラクターの状態で満たしている条件は、サーバーがここで達成にする。
  Future<Achievements> list({required String me}) async =>
      Achievements.fromJson(
        await _api.get('/api/achievements', query: {'me': me})
            as Map<String, dynamic>,
      );

  /// 達成したアチーブメント [id] の報酬を受け取る。確認と記録はサーバーが行い、その表示を返す。
  Future<CharacterRunResult> claim({
    required String appUserId,
    required String id,
  }) async => CharacterRunResult.fromJson(
    await _api.post('/api/achievements/claim', {
          'appUserId': appUserId,
          'id': id,
        })
        as Map<String, dynamic>,
  );
}
