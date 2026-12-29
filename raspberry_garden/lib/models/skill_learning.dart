/// 習得条件の1つと、満たしているか。
class LearnCondition {
  const LearnCondition(this.text, {required this.met});

  final String text;
  final bool met;
}

/// 決意を消費して習得するもの1つ（スキルかクラス）。条件も必要な決意も、サーバーが今のキャラクターで決める。
class LearnEntry {
  const LearnEntry({
    required this.name,
    this.isClass = false,
    this.learned = false,
    this.kind = otherKind,
    this.rank = 0,
    this.className = '',
    this.group = '',
    this.categories = const [],
    this.items = const [],
    this.cost = 0,
    this.baseCost = 0,
    this.conditions = const [],
    this.notes = const [],
  });

  factory LearnEntry.fromJson(
    Map<String, dynamic> json, {
    bool isClass = false,
  }) {
    final name = json['name']?.toString() ?? '';
    return LearnEntry(
      name: name,
      isClass: isClass,
      learned: json['learned'] == true,
      kind: json['kind']?.toString() ?? otherKind,
      rank: (json['rank'] as num?)?.toInt() ?? 0,
      className: isClass ? name : json['className']?.toString() ?? '',
      group: json['group']?.toString() ?? '',
      categories: _strings(json['categories']),
      items: _strings(json['items']),
      cost: (json['cost'] as num?)?.toInt() ?? 0,
      baseCost: (json['baseCost'] as num?)?.toInt() ?? 0,
      conditions: [
        for (final c in json['conditions'] as List? ?? const [])
          if (c is Map<String, dynamic>)
            LearnCondition(c['text']?.toString() ?? '', met: c['met'] == true),
      ],
      notes: _strings(json['notes']),
    );
  }

  /// どのクラスのものでもないスキルの大分類。
  static const otherKind = 'そのほか';

  static List<String> _strings(Object? list) => [
    for (final e in list as List? ?? const []) e.toString(),
  ];

  final String name;

  /// クラスか（スキルでなければ true）。
  final bool isClass;

  /// もう習得しているか（クラスだけ。習得済みのスキルは一覧に来ない）。
  final bool learned;

  /// 大分類（戦士 など）。
  final String kind;

  /// クラスのランク。どのクラスのものでもないスキル（共通スキルなど）は 0。
  final int rank;

  /// クラスの名前。どのクラスのものでもないスキルは空。
  final String className;

  /// スキルの見出し（ウォーリアスキル など）。
  final String group;
  final List<String> categories;

  /// 習得したときに取得するアイテム（クラスだけ）。
  final List<String> items;

  /// このキャラクターが払う決意。
  final int cost;

  /// 習得条件に書かれている決意。
  final int baseCost;

  /// 決意のほかの習得条件。
  final List<LearnCondition> conditions;

  /// 決意が変わった理由（「クラス《ウォーリア》で30」など）。
  final List<String> notes;

  bool get met => conditions.every((c) => c.met);

  /// 検索の言葉（空白で区切ると、すべてを含むもの）に当てはまるか。
  bool matches(String query) {
    final text = [name, className, group, ...categories];
    final all = text.join('\n').toLowerCase();
    return query.toLowerCase().split(RegExp(r'\s+')).every(all.contains);
  }
}

/// 一覧の1枚：クラス1つと、そのクラスのスキル。クラスのものでなければ、同じ見出しのスキル（〈戦士共通スキル〉など）。
class LearnSection {
  const LearnSection({
    required this.kind,
    required this.rank,
    required this.name,
    this.entry,
    this.skills = const [],
  });

  final String kind;
  final int rank;

  /// クラスの名前か、スキルの見出し。
  final String name;

  /// クラスそのもの（習得済みでも入る）。クラスのものでなければ null。
  final LearnEntry? entry;
  final List<LearnEntry> skills;

  /// 開いたままかどうかを覚えるための、一覧の中で重ならない名前。
  String get key => '$kind/$name';
}

/// 習得できるスキル・クラスの一覧と、ログイン中のキャラクターの今の決意。
class SkillLearning {
  const SkillLearning({
    this.name = '',
    this.determination = 0,
    this.kinds = const [],
    this.classes = const [],
    this.skills = const [],
  });

  factory SkillLearning.fromJson(Map<String, dynamic> json) {
    List<LearnEntry> entries(String key, {required bool isClass}) => [
      for (final e in json[key] as List? ?? const [])
        if (e is Map<String, dynamic>) LearnEntry.fromJson(e, isClass: isClass),
    ];
    return SkillLearning(
      name: json['name']?.toString() ?? '',
      determination: (json['determination'] as num?)?.toInt() ?? 0,
      kinds: LearnEntry._strings(json['kinds']),
      classes: entries('classes', isClass: true),
      skills: entries('skills', isClass: false),
    );
  }

  final String name;
  final int determination;

  /// 大分類の並び（一般・戦士・射手・魔術師・支援 など。サーバーが決める）。
  final List<String> kinds;

  /// クラスとスキル。どちらも、サーバーが 大分類 → ランク の順に並べている。
  final List<LearnEntry> classes;
  final List<LearnEntry> skills;

  /// 今すぐ習得できるか（条件を満たしていて、決意も足りる）。
  bool canLearn(LearnEntry e) => !e.learned && e.met && e.cost <= determination;

  /// まだ習得していないもの（クラスとスキル）。
  Iterable<LearnEntry> get unlearned =>
      classes.where((c) => !c.learned).followedBy(skills);

  /// 1つの大分類の中身。クラスのものでないスキル → クラスのランクの順。
  /// [show] で選ぶときは、クラスもスキルも1つも残らない1枚は出さない。
  List<LearnSection> sections(
    String kind, {
    bool Function(LearnEntry e)? show,
  }) {
    final own = <String, List<LearnEntry>>{};
    final loose = <String, List<LearnEntry>>{};
    for (final s in skills) {
      if (s.kind != kind || !(show?.call(s) ?? true)) continue;
      final of = s.className.isEmpty ? loose : own;
      final key = s.className.isEmpty ? s.group : s.className;
      of.putIfAbsent(key, () => []).add(s);
    }
    return [
      for (final e in loose.entries)
        LearnSection(kind: kind, rank: 0, name: e.key, skills: e.value),
      for (final c in classes)
        if (c.kind == kind && ((show?.call(c) ?? true) || own[c.name] != null))
          LearnSection(
            kind: kind,
            rank: c.rank,
            name: c.name,
            entry: c,
            skills: own[c.name] ?? const [],
          ),
    ];
  }
}
