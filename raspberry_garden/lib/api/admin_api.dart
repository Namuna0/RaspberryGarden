import '../models/admin_data.dart';
import 'api_client.dart';

/// 管理者の操作（キャラクターの削除と、データベースの行の操作）。
/// どの要求にも管理者パスワードを付ける（サーバーの環境変数 ADMIN_PASSWORD と照らし合わせる）。
class AdminApi {
  const AdminApi(this._api);

  final ApiClient _api;

  /// 表の一覧（パスワードが合っているかの確認も兼ねる）。
  Future<List<AdminTable>> tables(String password) async {
    final data =
        await _api.post('/api/admin/tables', {'password': password})
            as Map<String, dynamic>;
    return [
      for (final t in data['tables'] as List<dynamic>? ?? [])
        AdminTable.fromJson(t as Map<String, dynamic>),
    ];
  }

  /// プレイヤーキャラクターの名前と、ログイン中か。
  Future<List<({String name, bool loggedIn})>> characters(
    String password,
  ) async {
    final data =
        await _api.post('/api/admin/characters', {'password': password})
            as Map<String, dynamic>;
    return [
      for (final c in data['characters'] as List<dynamic>? ?? [])
        if (c is Map<String, dynamic>)
          (name: c['name']?.toString() ?? '', loggedIn: c['loggedIn'] == true),
    ];
  }

  /// キャラクターを削除する。[confirm] には確認のため、もう一度名前を入れる。
  /// 返すのは、表ごとに消した行の数。
  Future<List<({String table, int rows})>> deleteCharacter(
    String password, {
    required String name,
    required String confirm,
  }) async {
    final data =
        await _api.post('/api/admin/character/delete', {
              'password': password,
              'name': name,
              'confirm': confirm,
            })
            as Map<String, dynamic>;
    return [
      for (final r in data['removed'] as List<dynamic>? ?? [])
        if (r is Map<String, dynamic>)
          (
            table: r['table']?.toString() ?? '',
            rows: (r['rows'] as num?)?.toInt() ?? 0,
          ),
    ];
  }

  /// 表の行（[search] は行のどこかに含まれる文字）。
  Future<AdminRowsPage> rows(
    String password, {
    required String table,
    String search = '',
    int offset = 0,
  }) async {
    final data =
        await _api.post('/api/admin/rows', {
              'password': password,
              'table': table,
              'search': search,
              'offset': offset,
            })
            as Map<String, dynamic>;
    return AdminRowsPage.fromJson(data);
  }

  /// 行を書き換える（[values] は変えた列だけ）。返すのはサーバーの知らせ。
  Future<String> update(
    String password, {
    required String table,
    required AdminRow row,
    required Map<String, Object?> values,
  }) => _write('/api/admin/row/update', {
    'password': password,
    'table': table,
    'ctid': row.ctid,
    'original': row.original,
    'values': values,
  });

  /// 行を追加する。
  Future<String> insert(
    String password, {
    required String table,
    required Map<String, Object?> values,
  }) => _write('/api/admin/row/insert', {
    'password': password,
    'table': table,
    'values': values,
  });

  /// 行を削除する。
  Future<String> delete(
    String password, {
    required String table,
    required AdminRow row,
  }) => _write('/api/admin/row/delete', {
    'password': password,
    'table': table,
    'ctid': row.ctid,
    'original': row.original,
  });

  Future<String> _write(String path, Map<String, Object?> body) async {
    final data = await _api.post(path, body) as Map<String, dynamic>;
    return data['message']?.toString() ?? '';
  }
}
