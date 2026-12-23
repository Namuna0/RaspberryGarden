/// 農地の画面の状態。農地エリアの説明と、Bot が毎日発表する季節・天候。
class FarmStatus {
  const FarmStatus({
    required this.farms,
    this.announcedAt,
    this.current = false,
    this.hasAreaData = true,
  });

  factory FarmStatus.fromJson(Map<String, dynamic> json) => FarmStatus(
    farms: [
      for (final f in json['farms'] as List<dynamic>? ?? [])
        FarmArea.fromJson(f as Map<String, dynamic>),
    ],
    announcedAt: DateTime.tryParse(
      json['announcedAt']?.toString() ?? '',
    )?.toLocal(),
    current: json['current'] == true,
    hasAreaData: json['hasAreaData'] != false,
  );

  final List<FarmArea> farms;

  /// 季節ロールの最後の発表の時刻（この端末の時刻）。まだ無ければ null。
  final DateTime? announcedAt;

  /// 最後の発表が、今日のものか。
  final bool current;

  /// 農地エリアの説明が登録されているか。
  final bool hasAreaData;
}

/// 農地1か所。
class FarmArea {
  const FarmArea({
    required this.region,
    required this.name,
    this.categories = const [],
    this.leases = const [],
    this.areaEffect = '',
    this.flavor = '',
    this.season,
    this.roll,
    this.weather = '',
    this.effect = '',
  });

  factory FarmArea.fromJson(Map<String, dynamic> json) => FarmArea(
    region: json['region']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    categories: [
      for (final c in json['categories'] as List<dynamic>? ?? []) c.toString(),
    ],
    leases: [
      for (final l in json['leases'] as List<dynamic>? ?? [])
        (
          name: (l as Map<String, dynamic>)['name']?.toString() ?? '',
          condition: l['condition']?.toString() ?? '',
        ),
    ],
    areaEffect: json['areaEffect']?.toString() ?? '',
    flavor: json['flavor']?.toString() ?? '',
    season: json['season']?.toString(),
    roll: (json['roll'] as num?)?.toInt(),
    weather: json['weather']?.toString() ?? '',
    effect: json['effect']?.toString() ?? '',
  );

  final String region;
  final String name;

  /// 農地エリア・気候。
  final List<String> categories;

  /// 借地契約の納屋と、得るための条件。
  final List<({String name, String condition})> leases;
  final String areaEffect;
  final String flavor;

  /// 春・夏・秋・冬。発表がまだ無ければ null。
  final String? season;

  /// 季節ロールの出目。
  final int? roll;

  /// 天候の名前。「なにもなし」は空。
  final String weather;
  final String effect;

  /// 開いて見る説明があるか。
  bool get hasDetails =>
      categories.isNotEmpty ||
      leases.isNotEmpty ||
      areaEffect.isNotEmpty ||
      flavor.isNotEmpty;
}
