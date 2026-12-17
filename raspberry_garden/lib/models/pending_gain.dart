/// 記録待ちの入手（採取・エネミーのドロップなどで得たが、まだ所有品に記録していないもの）。購入した品は Bot が所持品に記録するので入らない。
/// どのリストに入れるかは、プレイヤーが選ぶ。
class PendingGain {
  const PendingGain({
    required this.item,
    required this.count,
    this.lists = const [],
  });

  factory PendingGain.fromJson(Map<String, dynamic> json) => PendingGain(
    item: json['item']?.toString() ?? '',
    count: (json['count'] as num?)?.toInt() ?? 0,
    lists: [
      for (final l in json['lists'] as List<dynamic>? ?? []) l.toString(),
    ],
  );

  /// 状態の JSON の gains を読む。
  static List<PendingGain> listFrom(Object? json) => [
    for (final g in json as List<dynamic>? ?? [])
      if (g is Map<String, dynamic>) PendingGain.fromJson(g),
  ];

  /// アイテムの名前。
  final String item;

  /// 個数。
  final int count;

  /// 選べる記録先（所有品のリスト名。硬貨は「所持金」も）。
  final List<String> lists;

  /// 「飲み水×1」。
  String get label => '$item×$count';
}

/// 記録待ちの入手を記録した結果。
class GainRecordOutcome {
  const GainRecordOutcome({
    required this.ok,
    this.message = '',
    this.record = '',
    this.gains = const [],
  });

  factory GainRecordOutcome.fromJson(Map<String, dynamic> json) =>
      GainRecordOutcome(
        ok: json['ok'] == true,
        message: json['message']?.toString() ?? '',
        record: json['record']?.toString() ?? '',
        gains: PendingGain.listFrom(json['gains']),
      );

  /// 記録できたか。
  final bool ok;

  /// 記録できなかった理由。
  final String message;

  /// 記録した内容（実行した ?stg・?coin と、その表示）。
  final String record;

  /// まだ残っている記録待ちの入手。
  final List<PendingGain> gains;
}
