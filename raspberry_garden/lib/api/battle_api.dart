import '../models/battle_status.dart';
import 'api_client.dart';
import 'battle_declare.dart';

export 'battle_declare.dart';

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

  /// バトルの宣言。足りない入力・処理予定を聞くだけなら、サーバーの状態は変わらない（confirm のときだけ宣言する）。
  Future<BattleDeclareOutcome> declare(BattleDeclareRequest request, {required String appUserId}) async {
    final data = await _api.post('/api/battle/declare', {'appUserId': appUserId, ...request.toJson()}) as Map<String, dynamic>;
    return BattleDeclareOutcome.fromJson(data);
  }
}
