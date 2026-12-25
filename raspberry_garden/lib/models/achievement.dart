/// アチーブメントの状態。
enum AchievementState {
  /// まだ達成していない。
  locked,

  /// 達成していて、報酬を受け取れる。
  ready,

  /// 報酬を受け取った。
  claimed,
}

/// アチーブメント1件。達成したかどうかも報酬も、サーバーが決める。
class Achievement {
  const Achievement({
    required this.id,
    required this.section,
    required this.text,
    this.reward = '',
    this.amount = 0,
    this.state = AchievementState.locked,
    this.note = '',
  });

  factory Achievement.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key]?.toString() ?? '';
    return Achievement(
      id: text('id'),
      section: text('section'),
      text: text('text'),
      reward: text('reward'),
      amount: (json['amount'] as num?)?.toInt() ?? 0,
      state: switch (json['state']) {
        'ready' => AchievementState.ready,
        'claimed' => AchievementState.claimed,
        _ => AchievementState.locked,
      },
      note: text('note'),
    );
  }

  final String id;

  /// 分類（コンテンツ・成長 など）。
  final String section;

  /// 条件の文。
  final String text;
  final String reward;
  final int amount;
  final AchievementState state;

  /// 受け取ったキャラクターや、まだ達成できない理由。無ければ空。
  final String note;

  String get rewardText => '$reward×$amount';
}

/// アチーブメントの一覧。記録は利用者に付き、報酬は [name]（ログイン中のキャラクター）が受け取る。
class Achievements {
  const Achievements({
    this.name = '',
    this.message = '',
    this.items = const [],
  });

  factory Achievements.fromJson(Map<String, dynamic> json) => Achievements(
    name: json['name']?.toString() ?? '',
    message: json['message']?.toString() ?? '',
    items: [
      for (final a in json['achievements'] as List? ?? const [])
        if (a is Map<String, dynamic>) Achievement.fromJson(a),
    ],
  );

  final String name;

  /// 記録できないときなどの案内。無ければ空。
  final String message;
  final List<Achievement> items;

  List<Achievement> get ready => [
    for (final a in items)
      if (a.state == AchievementState.ready) a,
  ];

  /// 達成した数（まだ受け取っていないものも含む）。
  int get achieved =>
      items.where((a) => a.state != AchievementState.locked).length;

  /// 分類ごと（一覧に書かれた順）。
  Map<String, List<Achievement>> get sections {
    final groups = <String, List<Achievement>>{};
    for (final a in items) {
      groups.putIfAbsent(a.section, () => []).add(a);
    }
    return groups;
  }
}
