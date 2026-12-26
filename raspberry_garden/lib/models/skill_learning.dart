/// 習得条件の1つと、満たしているか。
class LearnCondition {
  const LearnCondition(this.text, {required this.met});

  final String text;
  final bool met;
}

/// 決意を消費して習得できるスキル1つ。条件も必要な決意も、サーバーが今のキャラクターで決める。
class LearnableSkill {
  const LearnableSkill({
    required this.name,
    this.group = '',
    this.categories = const [],
    this.cost = 0,
    this.baseCost = 0,
    this.byClass = false,
    this.conditions = const [],
    this.notes = const [],
  });

  factory LearnableSkill.fromJson(Map<String, dynamic> json) => LearnableSkill(
    name: json['name']?.toString() ?? '',
    group: json['group']?.toString() ?? '',
    categories: [
      for (final c in json['categories'] as List? ?? const []) c.toString(),
    ],
    cost: (json['cost'] as num?)?.toInt() ?? 0,
    baseCost: (json['baseCost'] as num?)?.toInt() ?? 0,
    byClass: json['byClass'] == true,
    conditions: [
      for (final c in json['conditions'] as List? ?? const [])
        if (c is Map<String, dynamic>)
          LearnCondition(c['text']?.toString() ?? '', met: c['met'] == true),
    ],
    notes: [for (final n in json['notes'] as List? ?? const []) n.toString()],
  );

  final String name;

  /// 一覧で分ける見出し（ウォーリアスキル など）。
  final String group;
  final List<String> categories;

  /// このキャラクターが払う決意。
  final int cost;

  /// 習得条件に書かれている決意。
  final int baseCost;

  /// 習得しているクラスのスキルか。
  final bool byClass;

  /// 決意のほかの習得条件。
  final List<LearnCondition> conditions;

  /// 決意が変わった理由（「クラス《ウォーリア》で30」など）。
  final List<String> notes;

  bool get met => conditions.every((c) => c.met);

  /// 検索の言葉（空白で区切ると、すべてを含むもの）に当てはまるか。
  bool matches(String query) {
    final text = [name, group, ...categories].join('\n').toLowerCase();
    return query
        .toLowerCase()
        .split(RegExp(r'\s+'))
        .every((word) => text.contains(word));
  }
}

/// 習得できるスキルの一覧と、ログイン中のキャラクターの今の決意。
class SkillLearning {
  const SkillLearning({
    this.name = '',
    this.determination = 0,
    this.learned = 0,
    this.skills = const [],
  });

  factory SkillLearning.fromJson(Map<String, dynamic> json) => SkillLearning(
    name: json['name']?.toString() ?? '',
    determination: (json['determination'] as num?)?.toInt() ?? 0,
    learned: (json['learned'] as num?)?.toInt() ?? 0,
    skills: [
      for (final s in json['skills'] as List? ?? const [])
        if (s is Map<String, dynamic>) LearnableSkill.fromJson(s),
    ],
  );

  final String name;
  final int determination;

  /// 習得しているスキルの数。
  final int learned;
  final List<LearnableSkill> skills;

  /// 今すぐ習得できるか（条件を満たしていて、決意も足りる）。
  bool canLearn(LearnableSkill skill) =>
      skill.met && skill.cost <= determination;

  /// 見出しごと。習得しているクラスのスキルがある見出しを先に、あとは一覧に書かれた順。
  Map<String, List<LearnableSkill>> groups(Iterable<LearnableSkill> skills) {
    final all = <String, List<LearnableSkill>>{};
    for (final s in skills) {
      all.putIfAbsent(s.group, () => []).add(s);
    }
    bool own(List<LearnableSkill> list) => list.any((s) => s.byClass);
    return {
      for (final e in all.entries)
        if (own(e.value)) e.key: e.value,
      for (final e in all.entries)
        if (!own(e.value)) e.key: e.value,
    };
  }
}
