/// 町で売れる所有品の一覧（/api/adventure/sale）。
class SaleOffer {
  const SaleOffer({
    this.label = '',
    this.message = '',
    this.note = '',
    this.goods = const [],
    this.maxKinds = 30,
  });

  factory SaleOffer.fromJson(Map<String, dynamic> json) => SaleOffer(
    label: json['label']?.toString() ?? '',
    message: json['message']?.toString() ?? '',
    note: json['note']?.toString() ?? '',
    maxKinds: (json['maxKinds'] as num?)?.toInt() ?? 30,
    goods: [
      for (final g in json['goods'] as List<dynamic>? ?? [])
        if (g is Map<String, dynamic>) SaleGood.fromJson(g),
    ],
  );

  /// 販売の宣言の名前（宣言するときに送る）。
  final String label;

  /// 売れない理由（町エリアではないなど）。売れるなら空。
  final String message;

  /// 売り値を増やすスキルの説明。無ければ空。
  final String note;
  final List<SaleGood> goods;

  /// 一度に売れる種類の数。
  final int maxKinds;

  /// [counts]（名前 → 数）を売って受け取るジルダ。端数は切り捨て（サーバーと同じ）。
  int total(Map<String, int> counts) {
    var sum = 0.0;
    for (final g in goods) {
      sum += (counts[g.name] ?? 0) ~/ g.unit * g.price * g.factor;
    }
    // 1.1倍などの小数の誤差で、1ジルダ少なくならないように
    return (sum + 1e-6).floor();
  }
}

/// 所有品1つ。[unit] 個で [price] ジルダ。
class SaleGood {
  const SaleGood({
    required this.name,
    this.list = '',
    this.held = 0,
    this.equipped = 0,
    this.price = 0,
    this.unit = 1,
    this.factor = 1,
    this.max = 0,
    this.reason = '',
  });

  factory SaleGood.fromJson(Map<String, dynamic> json) {
    int number(String key, [int fallback = 0]) =>
        (json[key] as num?)?.toInt() ?? fallback;
    final unit = number('unit', 1);
    return SaleGood(
      name: json['name']?.toString() ?? '',
      list: json['list']?.toString() ?? '',
      held: number('held'),
      equipped: number('equipped'),
      price: number('price'),
      unit: unit < 1 ? 1 : unit,
      factor: (json['factor'] as num?)?.toDouble() ?? 1,
      max: number('max'),
      reason: json['reason']?.toString() ?? '',
    );
  }

  final String name;

  /// 所有品のリストの名前（装備・道具など）。
  final String list;
  final int held;
  final int equipped;
  final int price;
  final int unit;

  /// 売り値の倍率（スキルなど）。
  final double factor;

  /// 売れる数（[unit] の倍数）。
  final int max;

  /// 売れない理由。売れるなら空。
  final String reason;

  /// 値段（「6ジルダ」「3個で1ジルダ」）。
  String get priceText => unit > 1 ? '$unit個で$priceジルダ' : '$priceジルダ';

  /// 持っている数（「所有12」「所有2・装備中1」）。
  String get heldText => equipped > 0 ? '所有$held・装備中$equipped' : '所有$held';
}
