import '../models/farm_status.dart';
import 'adventure_api.dart';
import 'api_client.dart';

/// 農地の画面の読み込み（農地エリアの説明と、Bot が発表した今日の季節・天候）。
class FarmApi {
  const FarmApi(this._api);

  final ApiClient _api;

  Future<FarmStatus> status() async =>
      FarmStatus.fromJson(await _api.get('/api/farm') as Map<String, dynamic>);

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
    await _api.post('/api/farm/send', {
      'message': message,
      'appUserId': appUserId,
      'farm': farm,
    });
  }
}
