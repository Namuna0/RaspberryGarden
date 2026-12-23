/// 農地1か所の記録（納屋・設置アイテム・敷地・栽培スペース・養牧スペース）。書かれていない欄は空。
/// 中身（設置アイテム・栽培しているもの・繋養しているもの）は、サーバーが整えた文章のまま持つ。
class FarmRecord {
  const FarmRecord({
    required this.name,
    this.barn = '',
    this.placed = '',
    this.lot = '',
    this.crop = '',
    this.crops = '',
    this.pasture = '',
    this.livestock = '',
  });

  factory FarmRecord.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key]?.toString() ?? '';
    return FarmRecord(
      name: text('name'),
      barn: text('barn'),
      placed: text('placed'),
      lot: text('lot'),
      crop: text('crop'),
      crops: text('crops'),
      pasture: text('pasture'),
      livestock: text('livestock'),
    );
  }

  final String name;
  final String barn;

  /// 「《プランター》×2, 《…》」。
  final String placed;

  /// 「使っている数/全体」。
  final String lot;
  final String crop;

  /// 1行に1つの「ソワンカの種×6」。
  final String crops;
  final String pasture;
  final String livestock;

  bool get isEmpty => [
    barn,
    placed,
    lot,
    crop,
    crops,
    pasture,
    livestock,
  ].every((v) => v.isEmpty);

  /// サーバーへ送る、農地記録の文章（チャットの ?set farm と同じ書き方）。
  String toText() {
    String space(String used, String contents) =>
        contents.isEmpty ? used : '$used\n$contents';
    return '●$name\n'
        '【納屋】$barn\n'
        '【設置アイテム】$placed\n'
        '【敷地】$lot\n'
        '【栽培スペース】${space(crop, crops)}\n'
        '【養牧スペース】${space(pasture, livestock)}';
  }
}

/// キャラクターの農地記録。[message] は、まだ使えないときの案内（ふだんは空）。
class FarmRecords {
  const FarmRecords({this.name = '', this.message = '', this.farms = const []});

  factory FarmRecords.fromJson(Map<String, dynamic> json) => FarmRecords(
    name: json['name']?.toString() ?? '',
    message: json['message']?.toString() ?? '',
    farms: [
      for (final f in json['farms'] as List? ?? const [])
        if (f is Map<String, dynamic>) FarmRecord.fromJson(f),
    ],
  );

  final String name;
  final String message;
  final List<FarmRecord> farms;
}
