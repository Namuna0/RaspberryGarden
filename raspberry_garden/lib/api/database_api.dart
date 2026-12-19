import 'api_client.dart';

/// データ検索（スキル・アイテム・エネミーなどの名前と文章）。
class DatabaseApi {
  const DatabaseApi(this._api);

  final ApiClient _api;

  Future<List<String>> suggest(String query) async {
    final data = await _api.get('/api/database/suggest', query: {'q': query}) as List<dynamic>;
    return data.map((e) => e.toString()).toList();
  }

  /// 名前の文章。見つからなければ null。kind が 'state' のときは状態のデータだけから探す。
  Future<String?> text(String name, {String? kind}) async {
    try {
      final data = await _api.get(
        '/api/database/${Uri.encodeComponent(name)}',
        query: kind == null ? null : {'kind': kind},
      ) as Map<String, dynamic>;
      return data['text']?.toString();
    } on ApiException catch (e) {
      if (e.statusCode == 404) return null;
      rethrow;
    }
  }

  /// 装備の名前ごとの装備部位（片手・両手・頭 など）。データに無い名前は入らない。
  Future<Map<String, List<String>>> equipSlots(List<String> names) async {
    if (names.isEmpty) return const {};
    final data = await _api.get(
      '/api/database/equipslots',
      query: {'name': names},
    ) as Map<String, dynamic>;
    final slots = data['slots'] as Map<String, dynamic>? ?? const {};
    return {
      for (final e in slots.entries)
        e.key: [for (final s in e.value as List<dynamic>) s.toString()],
    };
  }
}
