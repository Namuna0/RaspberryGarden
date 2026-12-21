import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/activity_state.dart';

void main() {
  test('特殊ステートの文章から、今日の残り回数・行動不能・最後に訪れた町を読む', () {
    const text =
        '●特殊ステート\n【宿回数】残り2/3\n【クエスト回数】残り3/3\n【採取回数】残り0/5\n【行動不能】12/18 6:00まで\n【最後に訪れた町】ハーセルドル\n';
    final state = readActivityState(text);
    expect(
      [for (final c in state.counts) '${c.label} ${c.left}/${c.limit}'],
      ['宿 2/3', 'クエスト 3/3', '採取 0/5'],
    );
    expect([for (final c in state.counts) c.spent], [false, false, true]);
    expect(state.down, '12/18 6:00まで');
    expect(state.lastTown, 'ハーセルドル');

    final fresh = readActivityState(
      '【宿回数】残り3/3\n【クエスト回数】残り3/3\n【行動不能】なし\n【最後に訪れた町】なし\n',
    );
    // 採取回数の欄が無い（列がまだ無い）ときは、採取を出さない
    expect([for (final c in fresh.counts) c.label], ['宿', 'クエスト']);
    expect(fresh.down, '');
    expect(fresh.lastTown, '');
    expect(readActivityState('').counts, isEmpty);
  });
}
