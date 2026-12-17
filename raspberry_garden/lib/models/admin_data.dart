import 'dart:convert';

/// データベースの表と、その列。
class AdminTable {
  const AdminTable({required this.name, required this.columns});

  factory AdminTable.fromJson(Map<String, dynamic> json) => AdminTable(
    name: json['name']?.toString() ?? '',
    columns: [
      for (final c in json['columns'] as List<dynamic>? ?? [])
        AdminColumn.fromJson(c as Map<String, dynamic>),
    ],
  );

  final String name;
  final List<AdminColumn> columns;
}

/// 表の列。type はデータベースの型の名前（jsonb・text・integer・text[] など）。
class AdminColumn {
  const AdminColumn({
    required this.name,
    required this.type,
    this.nullable = true,
    this.hasDefault = false,
  });

  factory AdminColumn.fromJson(Map<String, dynamic> json) => AdminColumn(
    name: json['name']?.toString() ?? '',
    type: json['type']?.toString() ?? '',
    nullable: json['nullable'] != false,
    hasDefault: json['hasDefault'] == true,
  );

  final String name;
  final String type;
  final bool nullable;
  final bool hasDefault;

  /// 値を JSON で書く列か（jsonb・json・配列）。
  bool get isJson => type == 'jsonb' || type == 'json' || type.endsWith('[]');
}

/// 表の行1つ。ctid と original（読んだときの行の JSON）は、書き込むときに同じ行かを確かめるために送り返す。
class AdminRow {
  const AdminRow({
    required this.ctid,
    required this.original,
    required this.values,
  });

  factory AdminRow.fromJson(Map<String, dynamic> json) => AdminRow(
    ctid: json['ctid']?.toString() ?? '',
    original: json['original']?.toString() ?? '{}',
    values: (json['values'] as Map<String, dynamic>?) ?? const {},
  );

  final String ctid;
  final String original;
  final Map<String, dynamic> values;
}

/// 表の行の1ページ。
class AdminRowsPage {
  const AdminRowsPage({
    required this.total,
    required this.offset,
    required this.pageSize,
    required this.rows,
  });

  factory AdminRowsPage.fromJson(Map<String, dynamic> json) => AdminRowsPage(
    total: (json['total'] as num?)?.toInt() ?? 0,
    offset: (json['offset'] as num?)?.toInt() ?? 0,
    pageSize: (json['pageSize'] as num?)?.toInt() ?? 50,
    rows: [
      for (final r in json['rows'] as List<dynamic>? ?? [])
        AdminRow.fromJson(r as Map<String, dynamic>),
    ],
  );

  final int total;
  final int offset;
  final int pageSize;
  final List<AdminRow> rows;
}

/// 値を入力欄に出す文字にする。JSON の列は整えた JSON、文字はそのまま、NULL は空。
String adminEditText(AdminColumn column, Object? value) {
  if (value == null) return '';
  if (value is String && !column.isJson) return value;
  if (value is Map || value is List) {
    return const JsonEncoder.withIndent('  ').convert(value);
  }
  return column.isJson ? jsonEncode(value) : value.toString();
}

/// 入力欄の文字を、送る値にする。JSON の列は JSON として読み（読めなければ FormatException）、
/// ほかは文字のまま送る（サーバーが列の型に変える）。[isNull] なら NULL。
Object? adminValueOf(AdminColumn column, String text, {bool isNull = false}) {
  if (isNull) return null;
  if (!column.isJson) return text;
  try {
    return jsonDecode(text);
  } on FormatException {
    throw FormatException('「${column.name}」の JSON を読めません。');
  }
}

/// 値が同じか（JSON にして比べる。数の 1 と文字の "1" は、文字の列なら同じとみなす）。
bool adminSameValue(AdminColumn column, Object? before, Object? after) {
  if (before == null || after == null) return before == after;
  if (!column.isJson) return before.toString() == after.toString();
  return jsonEncode(before) == jsonEncode(after);
}

/// 一覧に出す行の要約（最初のいくつかの列の値）。
String adminRowSummary(AdminTable table, AdminRow row, {int columns = 3}) {
  final parts = <String>[];
  for (final c in table.columns.take(columns)) {
    final v = row.values[c.name];
    var text = v == null ? 'NULL' : (v is String ? v : jsonEncode(v));
    if (text.length > 40) text = '${text.substring(0, 40)}…';
    parts.add('${c.name}: $text');
  }
  return parts.join('　');
}
