// 活動の画面に出す、キャラクターの日ごとの活動の様子。
// 特殊ステートの文章（チャットの ?show apsta と同じ内容）から読む。

import 'home_summary.dart';

/// 今日の残り回数1つ（宿・クエスト・採取）。
class ActivityCount {
  const ActivityCount(this.label, this.left, this.limit);

  /// 「宿」「クエスト」「採取」。
  final String label;
  final int left;
  final int limit;

  /// 今日の分を使い切ったか。
  bool get spent => left <= 0;
}

/// 活動の画面に出す内容。
class ActivityState {
  const ActivityState({
    this.counts = const [],
    this.down = '',
    this.lastTown = '',
  });

  /// 今日の残り回数（宿・クエスト・採取。読めないものは入らない）。
  final List<ActivityCount> counts;

  /// 行動不能のときの表示（「12/18 6:00まで」）。行動できれば空。
  final String down;

  /// 最後に訪れた町。無ければ空。
  final String lastTown;
}

/// クエストの進み具合の1行。
class QuestProgress {
  const QuestProgress({
    required this.label,
    required this.need,
    required this.done,
    this.held = false,
    this.detail = '',
  });

  factory QuestProgress.fromJson(Map<String, dynamic> json) => QuestProgress(
    label: json['label']?.toString() ?? '',
    need: (json['need'] as num?)?.toInt() ?? 1,
    done: [
      for (final d in json['done'] as List<dynamic>? ?? [])
        (d as num?)?.toInt() ?? 0,
    ],
    held: json['held'] == true,
    detail: json['detail']?.toString() ?? '',
  );

  final String label;

  /// クエスト1個に要る数。
  final int need;

  /// 今の数。受注した1個ごとに、先に受注したものから並ぶ（[held] なら、持っている数を1つだけ）。
  final List<int> done;

  /// 納品するものを持っている数か（減れば戻る）。
  final bool held;

  /// 内訳や、確かめていない条件。無ければ空。
  final String detail;

  /// 受注中の [count] 個それぞれの、今の数。持っている数は、先に受注したものから割り当てる。
  List<int> each(int count) {
    if (!held) return done;
    var left = done.isEmpty ? 0 : done.first;
    return [
      for (var i = 0; i < count; i++)
        () {
          final used = left < need ? left : need;
          left -= used;
          return used;
        }(),
    ];
  }
}

/// 受注中のクエスト1つ。
class AcceptedQuest {
  const AcceptedQuest({
    required this.name,
    this.place = '',
    this.acceptedAt = '',
    this.text = '',
    this.count = 1,
    this.progress = const [],
    this.note = '',
    this.reward = '',
    this.ready = false,
    this.abandon = '',
  });

  factory AcceptedQuest.fromJson(Map<String, dynamic> json) => AcceptedQuest(
    name: json['name']?.toString() ?? '',
    place: [
      for (final key in const ['area', 'facility'])
        if ((json[key]?.toString() ?? '').isNotEmpty) json[key].toString(),
    ].join('・'),
    acceptedAt: json['acceptedAt']?.toString() ?? '',
    text: json['text']?.toString() ?? '',
    count: (json['count'] as num?)?.toInt() ?? 1,
    progress: [
      for (final p in json['progress'] as List<dynamic>? ?? [])
        if (p is Map<String, dynamic>) QuestProgress.fromJson(p),
    ],
    note: json['note']?.toString() ?? '',
    reward: json['reward']?.toString() ?? '',
    ready: json['ready'] == true,
    abandon: json['abandon']?.toString() ?? '',
  );

  final String name;

  /// 受注した場所（エリア・施設）。
  final String place;
  final String acceptedAt;

  /// クエストの全文（依頼人の言葉まで）。クエストのデータが無ければ空。
  final String text;

  /// 受注中の数（同じクエストをまとめて受注したとき）。
  final int count;

  /// 進み具合（討伐した数・移動した道順・納品するものの数）。数えられない依頼なら空。
  final List<QuestProgress> progress;

  /// 自動では数えていない依頼内容があることの知らせ。無ければ空。
  final String note;

  /// 報酬を受け取れる（納品する）場所と、達成したことの知らせ。届いていなければ空。
  final String reward;

  /// 達成していて、報酬を受け取れるものがあるか。
  final bool ready;

  /// 1個放棄する宣言の名前（宣言できることの一覧の名前）。
  final String abandon;

  /// 「羊皮紙を集めて ×3」
  String get title => count > 1 ? '$name ×$count' : name;
}

/// 特殊ステートの文章の、今日の残り回数（宿・クエスト・採取。無いものは飛ばす）。
List<ActivityCount> readActivityCounts(String stateText) => [
  for (final (label, short) in const [
    ('宿回数', '宿'),
    ('クエスト回数', 'クエスト'),
    ('採取回数', '採取'),
  ])
    if (RegExp('【$label】残り(-?\\d+)/(\\d+)').firstMatch(stateText) case final m?)
      ActivityCount(short, int.parse(m.group(1)!), int.parse(m.group(2)!)),
];

/// 特殊ステートの文章の【行動不能】。行動できる（「なし」・欄が無い）なら空。
String readActivityDown(String stateText) {
  final value = homeValue(stateText, '行動不能') ?? '';
  return value == 'なし' ? '' : value;
}

/// 特殊ステートの文章を読む。
ActivityState readActivityState(String stateText) {
  final town = homeValue(stateText, '最後に訪れた町') ?? '';
  return ActivityState(
    counts: readActivityCounts(stateText),
    down: readActivityDown(stateText),
    lastTown: town == 'なし' ? '' : town,
  );
}
