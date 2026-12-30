/// 農地でできる作業1つ（植え付け・収穫・繋養 など）。できるかどうかも結果も、サーバーが決める。
class FarmWork {
  const FarmWork({
    required this.action,
    required this.item,
    this.notes = '',
    this.max = 0,
    this.refusal = '',
    this.detail = '',
    this.owned = false,
    this.held = 0,
    this.feedCategory = '',
    this.feedCount = 0,
    this.feeds = const [],
    this.rerolls = const [],
  });

  factory FarmWork.fromJson(Map<String, dynamic> json) {
    String text(String key) => json[key]?.toString() ?? '';
    int number(String key) => (json[key] as num?)?.toInt() ?? 0;
    List<({String name, int count})> items(String key) => [
      for (final f in json[key] as List? ?? const [])
        if (f is Map<String, dynamic>)
          (
            name: f['name'].toString(),
            count: (f['count'] as num?)?.toInt() ?? 0,
          ),
    ];
    return FarmWork(
      action: text('action'),
      item: text('item'),
      notes: text('notes'),
      max: number('max'),
      refusal: text('refusal'),
      detail: text('detail'),
      owned: json['owned'] == true,
      held: number('held'),
      feedCategory: text('feedCategory'),
      feedCount: number('feedCount'),
      feeds: items('feeds'),
      rerolls: items('rerolls'),
    );
  }

  /// 行動の名前。説明が登録されていないものは空（理由だけを見せる）。
  final String action;
  final String item;

  /// 植え付けた日など。同じアイテムでも、これが違えば分けて数える。
  final String notes;

  /// 一度に行える数。
  final int max;

  /// 今できない理由（できるなら空）。
  final String refusal;

  /// 書かれている条件と効果。
  final String detail;

  /// 所有品を使う作業か（農地にあるものへの作業なら false）。
  final bool owned;

  /// そのものの数（農地にある数、または所有している数）。
  final int held;

  /// 〈食べ物〉などカテゴリーで書かれた消費と、1つにつき使う数。無ければ空。
  final String feedCategory;
  final int feedCount;
  final List<({String name, int count})> feeds;

  /// 通常の失敗をしたときに、1つ使って振り直せる所有品と、所有している数。
  final List<({String name, int count})> rerolls;

  bool get possible => refusal.isEmpty && action.isNotEmpty && max > 0;

  /// [count] つ行うのに足りる [feeds]。
  List<({String name, int count})> feedsFor(int count) => [
    for (final f in feeds)
      if (f.count >= feedCount * count) f,
  ];
}
