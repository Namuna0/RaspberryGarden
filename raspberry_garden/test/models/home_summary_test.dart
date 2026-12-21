import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/home_summary.dart';

void main() {
  test('ステータス・リソース・所有品・特殊ステートの文章から、ホームに出す値を読む', () {
    expect(readHomeLevel('●成長\n【レベル】12\n【経験値】30\n'), 12);
    expect(readHomeLevel('●成長\n【経験値】30\n'), isNull);

    final gauges = readHomeGauges(
      '✥ページ1\n●リソース\n【HP】50/660【SP】40/66\n【SAN】700/726【MP】43/43\n【倍率】1.0\n',
    );
    expect(
      [for (final g in gauges) '${g.label} ${g.now}/${g.max}'],
      ['HP 50/660', 'SP 40/66', 'SAN 700/726', 'MP 43/43'],
    );
    expect(gauges.first.rate, closeTo(50 / 660, 1e-9));
    // 最大値が 0、今の値が最大を超える・負のときも、棒の長さは 0〜1
    expect(const HomeGauge('HP', 5, 0).rate, 0);
    expect(const HomeGauge('HP', 70, 60).rate, 1);
    expect(const HomeGauge('HP', -3, 60).rate, 0);
    expect(readHomeGauges('【HP】0/0'), hasLength(1));
    expect(readHomeGauges(''), isEmpty);

    expect(readHomeCoins('【所持金】12ジルダ\n《ジルダ銅貨》×12\n'), '12ジルダ');
    expect(readHomeCoins('●装備\n'), '');

    const state =
        '●特殊ステート\n【宿回数】残り2/3\n【クエスト回数】残り3/3\n【採取回数】残り0/5\n【行動不能】12/18 6:00まで\n';
    expect(
      [for (final d in readHomeDaily(state)) '${d.label} ${d.left}/${d.limit}'],
      ['宿 2/3', 'クエスト 3/3', '採取 0/5'],
    );
    expect(readHomeDown(state), '12/18 6:00まで');
    expect(readHomeDown('【行動不能】なし\n'), '');
    // 採取回数の欄が無い（列がまだ無い）ときは、採取を出さない
    expect(
      [for (final d in readHomeDaily('【宿回数】残り3/3\n【クエスト回数】残り3/3\n')) d.label],
      ['宿', 'クエスト'],
    );
  });
}
