/// エリア情報の画面の状態。世界地図のピン（エリアのまとまり）と、そこにいるキャラクター。
class AreaMapStatus {
  const AreaMapStatus({
    required this.groups,
    this.me,
    this.myGroup,
    this.canEdit = false,
  });

  factory AreaMapStatus.fromJson(Map<String, dynamic> json) => AreaMapStatus(
    groups: [
      for (final g in json['groups'] as List<dynamic>? ?? [])
        AreaMapGroup.fromJson(g as Map<String, dynamic>),
    ],
    me: json['me']?.toString(),
    myGroup: json['myGroup']?.toString(),
    canEdit: json['canEdit'] == true,
  );

  /// 国・エリアの順に並んだまとまり（誰もいないものも含む）。
  final List<AreaMapGroup> groups;

  /// ログイン中のキャラクターの名前（未ログインなら null）。
  final String? me;

  /// ログイン中のキャラクターがいるまとまりの名前。
  final String? myGroup;

  /// ピンを置く・動かすことができるか。
  final bool canEdit;

  /// だれかがいるまとまり。
  Iterable<AreaMapGroup> get occupied =>
      groups.where((g) => g.characters.isNotEmpty);

  /// 国ごとにまとめる（並びは届いた順のまま）。
  Map<String, List<AreaMapGroup>> byCountry(Iterable<AreaMapGroup> groups) {
    final result = <String, List<AreaMapGroup>>{};
    for (final g in groups) {
      result.putIfAbsent(g.country, () => []).add(g);
    }
    return result;
  }
}

/// 地図のピン1つ（現在位置表示と同じ、エリアのまとまり）。
class AreaMapGroup {
  const AreaMapGroup({
    required this.name,
    this.country = '',
    this.characters = const [],
    this.x,
    this.y,
  });

  factory AreaMapGroup.fromJson(Map<String, dynamic> json) => AreaMapGroup(
    name: json['name']?.toString() ?? '',
    country: json['country']?.toString() ?? '',
    characters: [
      for (final c in json['characters'] as List<dynamic>? ?? []) c.toString(),
    ],
    x: (json['x'] as num?)?.toDouble(),
    y: (json['y'] as num?)?.toDouble(),
  );

  final String name;

  /// 国（「マーゼランド王国」など）。
  final String country;
  final List<String> characters;

  /// 地図の幅・高さに対する位置（0～1）。未配置なら null。
  final double? x;
  final double? y;

  bool get placed => x != null && y != null;
}
