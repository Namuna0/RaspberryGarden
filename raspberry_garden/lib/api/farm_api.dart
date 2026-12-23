import '../models/farm_status.dart';
import 'api_client.dart';

/// 農地の画面の読み込み（農地エリアの説明と、Bot が発表した今日の季節・天候）。
class FarmApi {
  const FarmApi(this._api);

  final ApiClient _api;

  Future<FarmStatus> status() async =>
      FarmStatus.fromJson(await _api.get('/api/farm') as Map<String, dynamic>);
}
