import '../models/area_map.dart';
import 'api_client.dart';

/// エリア情報の画面の読み書き（世界地図のピンと、そこにいるキャラクター）。
class AreaMapApi {
  const AreaMapApi(this._api);

  final ApiClient _api;

  /// ピンと、そこにいるキャラクター。[me] はログイン中なら自分の居場所も返す。
  /// [areas] を渡すと、そのエリアのまとまり（ピン）の名前も返す（areaGroups）。
  Future<AreaMapStatus> map({
    required String me,
    List<String> areas = const [],
  }) async {
    final data =
        await _api.get(
              '/api/areas/map',
              query: {'me': me, if (areas.isNotEmpty) 'area': areas},
            )
            as Map<String, dynamic>;
    return AreaMapStatus.fromJson(data);
  }

  /// ピンを置く・動かす（[x]・[y] は地図の幅・高さに対する割合）。どちらも null ならピンを外す。
  Future<void> setPoint({
    required String appUserId,
    required String name,
    double? x,
    double? y,
  }) async {
    await _api.post('/api/areas/map/point', {
      'appUserId': appUserId,
      'name': name,
      'x': x,
      'y': y,
    });
  }
}
