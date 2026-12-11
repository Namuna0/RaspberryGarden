import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/character_slots.dart';

void main() {
  const equipmentText = '✥ページ1\n'
      '●装備\n'
      '【右手】鉄剣, 【左手】, 【頭】革帽子, 【胴体】, 【脚/足】革靴, 【アクセサリー1】指輪, 【アクセサリー2】\n'
      '●能力値B\n'
      '生命 10';

  test('装備の文章から、七つの欄の名前を順に読む（空の欄は空の文字）', () {
    expect(readEquipmentSlots(equipmentText), ['鉄剣', '', '革帽子', '', '革靴', '指輪', '']);
  });

  test('所有品の●装備の一覧から、品の名前だけを読む', () {
    const inventoryText = '【所持金】100\n'
        '✥ページ1\n'
        '●装備\n'
        '鉄剣×1 10/10, 革鎧×2 5/5\n'
        '●貴重品\n'
        '金の鍵×1';

    expect(readEquipmentItems(inventoryText), ['鉄剣', '革鎧']);
  });

  test('●装備が無いときは、品は空の一覧になる', () {
    expect(readEquipmentItems('【所持金】100\n●貴重品\n金の鍵×1'), isEmpty);
  });

  test('空白を含まない名前だけを、コマンドの名前として認める', () {
    expect(isPlainName('鉄剣'), isTrue);
    expect(isPlainName(''), isFalse);
    expect(isPlainName('鉄 剣'), isFalse);
  });

  test('装備を一つ変えたときは、ほかの欄をそのまま残し、空の欄は「-」と書く', () {
    final slots = readEquipmentSlots(equipmentText);

    expect(
      equipmentCommand(slots, 1, '短剣'),
      '?set eqp 鉄剣 短剣 革帽子 - 革靴 指輪 -',
    );
  });

  test('装備を外すときは、その欄を「-」にして送る', () {
    final slots = readEquipmentSlots(equipmentText);

    expect(
      equipmentCommand(slots, 0, ''),
      '?set eqp - - 革帽子 - 革靴 指輪 -',
    );
  });

  test('両手武器のもう片方の欄は「複部位装備」として送り、ほかの欄の複部位装備もそのまま残す', () {
    final slots = readEquipmentSlots(equipmentText);
    final twoHanded = equipmentCommand(slots, 1, multiSlotFiller);

    expect(twoHanded, '?set eqp 鉄剣 複部位装備 革帽子 - 革靴 指輪 -');
    expect(
      equipmentCommand(['大剣', multiSlotFiller, '', '', '', '', ''], 2, '革帽子'),
      '?set eqp 大剣 複部位装備 革帽子 - - - -',
    );
  });

  test('所有品の更新は、ページ・リスト・アイテム・増減個数の順に送る', () {
    expect(storageCommand(2, '素材', '薬草', -3), '?stgp 2 素材 薬草 -3');
    expect(storageCommand(1, '装備', '鉄剣', 1), '?stgp 1 装備 鉄剣 1');
  });
}
