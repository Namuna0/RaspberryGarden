import 'farm_work.dart';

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

/// 農地の画面で使う、自分の農地1か所（今の記録・できる作業と、借地契約の納屋を借りられない理由）。
class OwnFarm {
  const OwnFarm({
    required this.record,
    this.refusals = const {},
    this.works = const [],
  });

  factory OwnFarm.fromJson(Map<String, dynamic> json) => OwnFarm(
    record: FarmRecord.fromJson(json['record'] as Map<String, dynamic>),
    refusals: {
      for (final l in json['leases'] as List? ?? const [])
        if (l is Map<String, dynamic>)
          l['name'].toString(): l['refusal']?.toString() ?? '',
    },
    works: [
      for (final w in json['works'] as List? ?? const [])
        if (w is Map<String, dynamic>) FarmWork.fromJson(w),
    ],
  );

  final FarmRecord record;

  /// 納屋の名前ごとの、借りられない理由（借りられるなら空）。サーバーが条件を確かめたもの。
  final Map<String, String> refusals;

  /// 農地の作業（今できないものも、理由つきで入る）。
  final List<FarmWork> works;
}

/// 自分の農地。[message] は、まだ使えないときの案内（ふだんは空）。
class OwnFarms {
  const OwnFarms({this.message = '', this.farms = const []});

  factory OwnFarms.fromJson(Map<String, dynamic> json) => OwnFarms(
    message: json['message']?.toString() ?? '',
    farms: [
      for (final f in json['farms'] as List? ?? const [])
        if (f is Map<String, dynamic>) OwnFarm.fromJson(f),
    ],
  );

  final String message;
  final List<OwnFarm> farms;

  OwnFarm? of(String farm) =>
      farms.where((f) => f.record.name == farm).firstOrNull;
}
