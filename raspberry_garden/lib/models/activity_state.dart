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

/// 受注中のクエスト1つ。
class AcceptedQuest {
  const AcceptedQuest({
    required this.name,
    this.place = '',
    this.acceptedAt = '',
    this.text = '',
    this.count = 1,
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
  );

  final String name;

  /// 受注した場所（エリア・施設）。
  final String place;
  final String acceptedAt;

  /// 依頼内容・報酬など。クエストのデータが無ければ空。
  final String text;

  /// 受注中の数（同じクエストをまとめて受注したとき）。
  final int count;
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
