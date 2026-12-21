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

  test('あいさつは時刻で変わり、名前を呼ぶ', () {
    expect(
      homeGreeting('ゾルファ', DateTime(2026, 12, 21, 7)),
      startsWith('おはようございます、ゾルファ。'),
    );
    expect(
      homeGreeting('ゾルファ', DateTime(2026, 12, 21, 12)),
      startsWith('こんにちは、ゾルファ。'),
    );
    expect(
      homeGreeting('ゾルファ', DateTime(2026, 12, 21, 18)),
      startsWith('おかえりなさい、ゾルファ。'),
    );
    expect(
      homeGreeting('ゾルファ', DateTime(2026, 12, 21, 2)),
      startsWith('夜更かしですか、ゾルファ。'),
    );
    expect(
      homeGreeting('', DateTime(2026, 12, 21, 7)),
      startsWith('おはようございます。'),
    );
  });

  test('ひとこと：今の様子（戦闘・記録待ち・深い傷・採取の残り）に合わせる。ルールの単語の括弧は使わない', () {
    final now = DateTime(2026, 12, 21, 12);
    final guest = homeLines(const HomeSummary(), now);
    expect(guest.first, contains('ログイン'));

    final lines = homeLines(
      const HomeSummary(
        loggedIn: true,
        name: 'ゾルファ',
        gauges: [HomeGauge('HP', 50, 660)],
        daily: [HomeDaily('宿', 2, 3), HomeDaily('採取', 3, 5)],
        area: 'ハーセルドル',
        battle: true,
        pendingGains: 2,
      ),
      now,
    );
    expect(lines.first, startsWith('こんにちは、ゾルファ。'));
    expect(lines, contains('戦いの途中のようです。バトルから続きをどうぞ。'));
    expect(lines, contains('記録待ちの入手が2種類あります。冒険の画面から記録できますよ。'));
    expect(lines, contains('傷が深いようです。宿でゆっくり休みましょう。'));
    expect(lines, contains('今はハーセルドルにいるのですね。'));
    expect(lines, contains('今日の採取は、あと3回できますよ。'));
    expect(lines.join(), isNot(contains('《')));

    final spent = homeLines(
      const HomeSummary(
        loggedIn: true,
        name: 'ゾルファ',
        gauges: [HomeGauge('HP', 600, 660)],
        daily: [HomeDaily('採取', 0, 5)],
        down: '12/18 6:00まで',
      ),
      now,
    );
    expect(spent, contains('今は体を休めるときです（行動不能：12/18 6:00まで）。'));
    expect(spent, contains('今日の採取はおしまいです。また明日、午前6時からですね。'));
    expect(spent.where((l) => l.contains('傷が深い')), isEmpty);
  });
}
