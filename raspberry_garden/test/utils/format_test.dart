import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/utils/format.dart';
import 'package:raspberry_garden/widgets/chat/chat_message_list.dart';

void main() {
  test('数字：整数はそのまま、小数は1桁', () {
    expect(formatNumber(132), '132');
    expect(formatNumber(4.5), '4.5');
    expect(formatNumber(4.25), '4.3');
  });

  test('時刻：HH:mm（端末の時刻）', () {
    expect(formatClock(DateTime(2026, 12, 10, 9, 4)), '09:04');
  });

  test('頭文字：空なら ?、名前があれば先頭の1文字', () {
    expect(initialOf('  '), '?');
    expect(initialOf(' ミルフィ '), 'ミ');
    expect(initialOf('【Raspberry Garden】ゾルファ'), 'ゾ');
    expect(initialOf('【Raspberry Garden】'), '【');
  });

  test('Discord の絵文字の名前を表示できる絵文字に直す', () {
    expect(normalizeDiscordText(':game_die: 1d100 → 87'), '🎲 1d100 → 87');
    expect(normalizeDiscordText('ありがとう :heart:'), 'ありがとう ❤️');
  });
}
