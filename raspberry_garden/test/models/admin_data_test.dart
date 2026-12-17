import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/admin_data.dart';

void main() {
  const text = AdminColumn(name: 'id', type: 'text');
  const json = AdminColumn(name: 'skill_list', type: 'jsonb');
  const number = AdminColumn(name: 'gold_coin', type: 'smallint');

  test('入力欄には、文字はそのまま、JSON は整えて、NULL は空で出す', () {
    expect(adminEditText(text, 'テスト勇者'), 'テスト勇者');
    expect(adminEditText(json, ['角撃', 'ヒール']), '[\n  "角撃",\n  "ヒール"\n]');
    expect(adminEditText(number, 2), '2');
    expect(adminEditText(text, null), '');
  });

  test('入力欄の文字を送る値にする（JSON の列は JSON として読む）', () {
    expect(adminValueOf(text, 'abc'), 'abc');
    expect(adminValueOf(json, '["角撃"]'), ['角撃']);
    expect(adminValueOf(number, '7'), '7');
    expect(adminValueOf(text, 'x', isNull: true), isNull);
    expect(() => adminValueOf(json, '[壊れた'), throwsFormatException);
  });

  test('変えていない列は送らない', () {
    expect(adminSameValue(number, 2, '2'), isTrue);
    expect(adminSameValue(json, ['a'], ['a']), isTrue);
    expect(adminSameValue(json, ['a'], ['b']), isFalse);
    expect(adminSameValue(text, null, ''), isFalse);
  });
}
