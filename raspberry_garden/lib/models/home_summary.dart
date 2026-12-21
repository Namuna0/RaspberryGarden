// ホームの画面に出す、キャラクターの今の様子。
// ステータス・リソース・所有品・特殊ステートの文章（チャットの ?show と同じ内容）から、要るところだけを読む。

/// リソース1つ（HP・SP・SAN・MP）の今の値と最大値。
class HomeGauge {
  const HomeGauge(this.label, this.now, this.max);

  final String label;
  final int now;
  final int max;

  /// 棒の長さ（0〜1）。最大値が分からなければ 0。
  double get rate => max <= 0 ? 0 : (now / max).clamp(0.0, 1.0);
}

/// 今日の残り回数1つ（宿・クエスト・採取）。
class HomeDaily {
  const HomeDaily(this.label, this.left, this.limit);

  final String label;
  final int left;
  final int limit;
}

/// ホームの画面に出す内容。ログインしていなければ [loggedIn] が false で、ほかは空。
class HomeSummary {
  const HomeSummary({
    this.loggedIn = false,
    this.name = '',
    this.iconUrl,
    this.level,
    this.coins = '',
    this.spiritStones,
    this.gauges = const [],
    this.daily = const [],
    this.down = '',
    this.area = '',
    this.battle = false,
    this.pendingGains = 0,
  });

  final bool loggedIn;
  final String name;
  final String? iconUrl;
  final int? level;

  /// 所持金の表示（「12ジルダ」）。読めなければ空。
  final String coins;

  /// 精霊石の数（所有品の全ページの合計）。読めなければ null。
  final int? spiritStones;
  final List<HomeGauge> gauges;
  final List<HomeDaily> daily;

  /// 行動不能のときの表示（「12/18 6:00まで」）。行動できれば空。
  final String down;

  /// 今いるエリアの名前。分からなければ空。
  final String area;

  /// 戦闘・探索の途中か。
  final bool battle;

  /// 記録待ちの入手の数。
  final int pendingGains;

  HomeGauge? gauge(String label) {
    for (final g in gauges) {
      if (g.label == label) return g;
    }
    return null;
  }
}

String? _value(String text, String label) => RegExp(
  '【${RegExp.escape(label)}】([^【\r\n`]*)',
).firstMatch(text)?.group(1)?.trim();

/// ステータスの文章の【レベル】。読めなければ null。
int? readHomeLevel(String statusText) {
  final m = RegExp(r'^-?\d+').firstMatch(_value(statusText, 'レベル') ?? '');
  return m == null ? null : int.parse(m.group(0)!);
}

/// リソースの文章の【HP】50/660 などを、HP・SP・SAN・MP の順に読む（無いものは飛ばす）。
List<HomeGauge> readHomeGauges(String resourcesText) {
  final found = <String, HomeGauge>{};
  for (final m in RegExp(
    r'【(HP|SP|SAN|MP)】(-?\d+)/(-?\d+)',
  ).allMatches(resourcesText)) {
    found.putIfAbsent(
      m.group(1)!,
      () => HomeGauge(
        m.group(1)!,
        int.parse(m.group(2)!),
        int.parse(m.group(3)!),
      ),
    );
  }
  return [
    for (final label in const ['HP', 'SP', 'SAN', 'MP']) ?found[label],
  ];
}

/// 所有品の文章の【所持金】（「12ジルダ」）。無ければ空。
String readHomeCoins(String inventoryText) =>
    _value(inventoryText, '所持金') ?? '';

/// 特殊ステートの文章の、今日の残り回数（宿・クエスト・採取。無いものは飛ばす）。
List<HomeDaily> readHomeDaily(String stateText) => [
  for (final (label, short) in const [
    ('宿回数', '宿'),
    ('クエスト回数', 'クエスト'),
    ('採取回数', '採取'),
  ])
    if (RegExp('【$label】残り(-?\\d+)/(\\d+)').firstMatch(stateText) case final m?)
      HomeDaily(short, int.parse(m.group(1)!), int.parse(m.group(2)!)),
];

/// 特殊ステートの文章の【行動不能】。行動できる（「なし」・欄が無い）なら空。
String readHomeDown(String stateText) {
  final value = _value(stateText, '行動不能') ?? '';
  return value == 'なし' ? '' : value;
}
