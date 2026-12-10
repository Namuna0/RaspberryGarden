import '../models/battle_status.dart';
import 'api_client.dart';

/// 戦況（今の戦闘の状態と、味方・エネミーの HP など）。
class BattleApi {
  const BattleApi(this._api);

  final ApiClient _api;

  Future<BattleStatus> status({required String me}) async {
    final data = await _api.get('/api/battle/status', query: {'me': me}) as Map<String, dynamic>;
    return BattleStatus.fromJson(data);
  }
}
