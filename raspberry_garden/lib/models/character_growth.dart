/// 成長点（/api/character/growth）。レベルアップで得た点を成長能力値に割り振る（振り戻しはできない）。
class CharacterGrowth {
  const CharacterGrowth({
    required this.level,
    required this.earned,
    required this.spent,
    required this.remaining,
    required this.perAbilityLimit,
    required this.perLevelUpLimit,
    required this.abilities,
  });

  factory CharacterGrowth.fromJson(Map<String, dynamic> json) =>
      CharacterGrowth(
        level: (json['level'] as num?)?.toInt() ?? 0,
        earned: (json['earned'] as num?)?.toInt() ?? 0,
        spent: (json['spent'] as num?)?.toInt() ?? 0,
        remaining: (json['remaining'] as num?)?.toInt() ?? 0,
        perAbilityLimit: (json['perAbilityLimit'] as num?)?.toInt() ?? 0,
        perLevelUpLimit: (json['perLevelUpLimit'] as num?)?.toInt() ?? 10,
        abilities: [
          for (final a in json['abilities'] as List<dynamic>? ?? const [])
            GrowthAbility.fromJson(a as Map<String, dynamic>),
        ],
      );

  final int level;

  /// レベルアップ（とライフパス）で得た成長点の合計。
  final int earned;

  /// 成長能力値に割り振った成長点の合計。
  final int spent;

  /// まだ割り振れる成長点。
  final int remaining;

  /// 1つの能力値の成長の上限（レベルアップ1回につき [perLevelUpLimit]）。
  final int perAbilityLimit;
  final int perLevelUpLimit;
  final List<GrowthAbility> abilities;
}

/// 能力値ごとの成長（code は ?set vit などのコード）。
class GrowthAbility {
  const GrowthAbility({
    required this.code,
    required this.label,
    required this.growth,
  });

  factory GrowthAbility.fromJson(Map<String, dynamic> json) => GrowthAbility(
    code: json['code']?.toString() ?? '',
    label: json['label']?.toString() ?? '',
    growth: (json['growth'] as num?)?.toInt() ?? 0,
  );

  final String code;
  final String label;
  final int growth;
}

/// サーバーが既存のコマンドで行った操作の結果（実行したコマンドと、その表示）。
class CharacterRunResult {
  const CharacterRunResult({
    required this.ok,
    this.message = '',
    this.record = '',
    this.growth,
  });

  factory CharacterRunResult.fromJson(Map<String, dynamic> json) =>
      CharacterRunResult(
        ok: json['ok'] == true,
        message: json['message']?.toString() ?? '',
        record: json['record']?.toString() ?? '',
        growth: json['growth'] is Map<String, dynamic>
            ? CharacterGrowth.fromJson(json['growth'] as Map<String, dynamic>)
            : null,
      );

  final bool ok;

  /// できなかった理由（できたときは空）。
  final String message;

  /// 実行したコマンドと、その処理が出した表示。
  final String record;

  /// 割り振りのあとの成長点（成長点の割り振りのときだけ）。
  final CharacterGrowth? growth;
}
