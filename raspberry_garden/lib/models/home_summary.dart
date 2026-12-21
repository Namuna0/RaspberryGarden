// ホームの画面に出す、キャラクターの今の様子。
// ステータス・リソース・所有品の文章（チャットの ?show と同じ内容）から、要るところだけを読む。

import 'activity_state.dart';

/// リソース1つ（HP・SP・SAN・MP）の今の値と最大値。
class HomeGauge {
  const HomeGauge(this.label, this.now, this.max);

  final String label;
  final int now;
  final int max;

  /// 棒の長さ（0〜1）。最大値が分からなければ 0。
  double get rate => max <= 0 ? 0 : (now / max).clamp(0.0, 1.0);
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
    this.area = '',
    this.battle = false,
    this.pendingGains = 0,
    this.activity = const ActivityState(),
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

  /// 今いるエリアの名前。分からなければ空。
  final String area;

  /// 戦闘・探索の途中か。
  final bool battle;

  /// 記録待ちの入手の数。
  final int pendingGains;

  /// 今日の活動の残り回数（宿・クエスト・採取）と行動不能。
  final ActivityState activity;

  HomeGauge? gauge(String label) {
    for (final g in gauges) {
      if (g.label == label) return g;
    }
    return null;
  }
}

/// 文章の【label】の値（その行の、次の【 までの部分）。無ければ null。
String? homeValue(String text, String label) => RegExp(
  '【${RegExp.escape(label)}】([^【\r\n`]*)',
).firstMatch(text)?.group(1)?.trim();

/// ステータスの文章の【レベル】。読めなければ null。
int? readHomeLevel(String statusText) {
  final m = RegExp(r'^-?\d+').firstMatch(homeValue(statusText, 'レベル') ?? '');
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
    homeValue(inventoryText, '所持金') ?? '';
