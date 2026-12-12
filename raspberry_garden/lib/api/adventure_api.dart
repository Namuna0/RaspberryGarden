import '../models/adventure_status.dart';
import 'api_client.dart';

/// 冒険の画面の読み取り。宣言の操作（?dec・?s 番号・?y など）は BattleApi.command で送る。
class AdventureApi {
  const AdventureApi(this._api);

  final ApiClient _api;

  /// 今いるエリアと、宣言の案内。ログインしていないときは 409 の ApiException になる。
  Future<AdventureStatus> status({required String me}) async {
    final data =
        await _api.get('/api/adventure', query: {'me': me})
            as Map<String, dynamic>;
    return AdventureStatus.fromJson(data);
  }
}
