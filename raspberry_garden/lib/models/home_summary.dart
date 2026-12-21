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

/// 時刻ごとのあいさつ（朝 5〜10時・昼 11〜16時・夕方 17〜20時・夜 21〜4時）。
String homeGreeting(String name, DateTime now) {
  final who = name.isEmpty ? '' : '、$name';
  return switch (now.hour) {
    >= 5 && < 11 => 'おはようございます$who。今日も良い旅になりますように。',
    >= 11 && < 17 => 'こんにちは$who。庭の木苺が色づいてきましたよ。',
    >= 17 && < 21 => 'おかえりなさい$who。夕暮れの庭は静かですね。',
    _ => '夜更かしですか$who。無理はなさらないでくださいね。',
  };
}

/// ウタレアのひとこと。先頭は時刻のあいさつ、続けて今の様子に合わせた言葉。押すたびに次を出す。
List<String> homeLines(HomeSummary s, DateTime now) {
  if (!s.loggedIn) {
    return const [
      'ようこそ、ラズベリーガーデンへ。まずはログインか、キャラクター作成をしてくださいね。',
      'あなたの物語が始まるのを、この庭で待っています。',
    ];
  }
  final hp = s.gauge('HP');
  final gather = s.daily.where((d) => d.label == '採取').firstOrNull;
  final inn = s.daily.where((d) => d.label == '宿').firstOrNull;
  return [
    homeGreeting(s.name, now),
    if (s.down.isNotEmpty) '今は体を休めるときです（行動不能：${s.down}）。',
    if (s.battle) '戦いの途中のようです。バトルから続きをどうぞ。',
    if (s.pendingGains > 0) '記録待ちの入手が${s.pendingGains}種類あります。冒険の画面から記録できますよ。',
    if (hp != null && hp.max > 0 && hp.rate <= .3)
      inn != null && inn.left <= 0
          ? '傷が深いようです。どうか無理をなさらないで。'
          : '傷が深いようです。宿でゆっくり休みましょう。',
    if (s.area.isNotEmpty) '今は${s.area}にいるのですね。',
    if (gather != null && gather.left > 0) '今日の採取は、あと${gather.left}回できますよ。',
    if (gather != null && gather.left <= 0) '今日の採取はおしまいです。また明日、午前6時からですね。',
    'あなたの旅路に、女神の加護がありますように。',
  ];
}
