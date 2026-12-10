import '../models/battle_status.dart';
import 'api_client.dart';

/// バトルの読み書き。戦況の読み取りと、バトルの操作（?enc・?battle start・?s 1 など）を送る。
class BattleApi {
  const BattleApi(this._api);

  final ApiClient _api;

  Future<BattleStatus> status({required String me}) async {
    final data = await _api.get('/api/battle/status', query: {'me': me}) as Map<String, dynamic>;
    return BattleStatus.fromJson(data);
  }

  /// バトルの操作を送る。操作の発言はチャットに残さず、Bot の案内だけがチャットに出る。
  Future<void> command({required String command, required String appUserId}) async {
    await _api.post('/api/battle/command', {'message': command, 'appUserId': appUserId});
  }
}
