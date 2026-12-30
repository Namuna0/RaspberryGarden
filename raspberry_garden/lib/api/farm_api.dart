import '../models/character_growth.dart';
import '../models/farm_record.dart';
import '../models/farm_status.dart';
import '../models/farm_work.dart';
import 'adventure_api.dart';
import 'api_client.dart';

/// 農地の画面の読み込み（農地エリアの説明と、Bot が発表した今日の季節・天候）。
class FarmApi {
  const FarmApi(this._api);

  final ApiClient _api;

  Future<FarmStatus> status() async =>
      FarmStatus.fromJson(await _api.get('/api/farm') as Map<String, dynamic>);

  /// 自分の農地の記録と、納屋を借りられるか。
  Future<OwnFarms> mine({required String me}) async => OwnFarms.fromJson(
    await _api.get('/api/farm/mine', query: {'me': me}) as Map<String, dynamic>,
  );

  /// 借地契約の納屋を借りる。条件の確認・支払い・記録はサーバーが行い、その表示を返す。
  Future<CharacterRunResult> lease({
    required String appUserId,
    required String farm,
    required String barn,
  }) async => CharacterRunResult.fromJson(
    await _api.post('/api/farm/lease', {
          'appUserId': appUserId,
          'farm': farm,
          'barn': barn,
        })
        as Map<String, dynamic>,
  );

  /// 農地の作業を行う。条件の確認・判定・記録はサーバーが行い、結果を返す。
  Future<CharacterRunResult> work({
    required String appUserId,
    required String farm,
    required FarmWork work,
    required int count,
    String feed = '',
    String reroll = '',
  }) async => CharacterRunResult.fromJson(
    await _api.post('/api/farm/work', {
          'appUserId': appUserId,
          'farm': farm,
          'action': work.action,
          'item': work.item,
          'notes': work.notes,
          'count': count,
          'feed': feed,
          'reroll': reroll,
        })
        as Map<String, dynamic>,
  );

  /// 農地 [farm] のスレッドの最近の発言（古い順）。
  Future<AdventureLog> log({required String me, required String farm}) async =>
      AdventureLog.fromJson(
        await _api.get('/api/farm/log', query: {'me': me, 'farm': farm})
            as Map<String, dynamic>,
      );

  /// 農地 [farm] のスレッドへ発言する（コマンドも送れる）。
  Future<void> send({
    required String message,
    required String appUserId,
    required String farm,
  }) async {
    await _api.speak('/api/farm/send', {
      'message': message,
      'appUserId': appUserId,
      'farm': farm,
    });
  }
}
