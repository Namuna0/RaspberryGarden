import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/models/rulebook.dart';

void main() {
  test('Wikiの書き方から見出し・箇条書き・データの文を組み立てる', () {
    const source = '''#contents

* &size(16){''❖1.1 ダイスについて❖''}; [#pa42a7b8]
・ランダムな値を決めます。
続きの行です。

** &size(16){''❖2.2  処理を間違えた場合②❖''}; [#l0ae3804]
- 1～2：〈右手〉
- 3～4：〈左手〉
 《スラッシュ》
 【発動ロール】1d100*[器用B] 目標値30
 ――――
&#42;：状態解除の誘発条件
「ルール-コンテンツ：❖7.3 戦闘エリア❖」
''';
    final book = RuleBook.parse('基本', source);
    expect(book.sections.map((s) => s.title), [
      '1.1 ダイスについて',
      '2.2 処理を間違えた場合②',
    ]);
    expect(book.sections.map((s) => s.level), [1, 2]);
    expect(book.sections[0].blocks.single.text, '・ランダムな値を決めます。\n続きの行です。');
    final blocks = book.sections[1].blocks;
    expect(blocks.map((b) => b.kind), [
      RuleBlockKind.bullet,
      RuleBlockKind.bullet,
      RuleBlockKind.data,
      RuleBlockKind.text,
    ]);
    // 「❖」はアプリの文字に無いので「◆」で出す。
    expect(blocks[3].text, endsWith('「ルール-コンテンツ：◆7.3 戦闘エリア◆」'));
    expect(blocks[2].text, '《スラッシュ》\n【発動ロール】1d100*[器用B] 目標値30\n────');
    // 文字参照の「*」は見出しにしない。
    expect(blocks[3].text, startsWith('*：状態解除の誘発条件\n'));
  });

  test('小見出し・手順・注意書き・表を見分ける', () {
    final book = RuleBook.parse('基本', '''* ''❖1.1 判定❖''
次の順番です。
●判定の手順
1. ダイスを振ります。
10. 目標値：30以上なら成功です。
○例
- 上の段
-- 下の段
※5以下は失敗です。
結果はこの表です。
|~目|~結果|h
|96～100|クリティカル|
| 1～5 |&#45;|

|《盗難》|2|
 《スラッシュ》
● 行の途中の●や1.5倍、※は、そのままの文です。
行の途中の●や1.5倍、※は、そのままの文です。
''');
    final blocks = book.sections.single.blocks;
    expect(blocks.map((b) => (b.kind, b.level, b.number, b.text)), [
      (RuleBlockKind.text, 1, '', '次の順番です。'),
      (RuleBlockKind.heading, 1, '', '判定の手順'),
      (RuleBlockKind.step, 1, '1', 'ダイスを振ります。'),
      (RuleBlockKind.step, 1, '10', '目標値：30以上なら成功です。'),
      (RuleBlockKind.heading, 2, '', '例'),
      (RuleBlockKind.bullet, 1, '', '上の段'),
      (RuleBlockKind.bullet, 2, '', '下の段'),
      (RuleBlockKind.note, 1, '', '5以下は失敗です。'),
      (RuleBlockKind.text, 1, '', '結果はこの表です。'),
      (RuleBlockKind.table, 1, '', '目 結果\n96〜100 クリティカル\n1〜5 -'),
      (RuleBlockKind.table, 1, '', '《盗難》 2'),
      (RuleBlockKind.data, 1, '', '《スラッシュ》'),
      (RuleBlockKind.heading, 1, '', '行の途中の●や1.5倍、※は、そのままの文です。'),
      (RuleBlockKind.text, 1, '', '行の途中の●や1.5倍、※は、そのままの文です。'),
    ]);
    expect(blocks[9].header, isTrue);
    expect(blocks[9].rows, [
      ['目', '結果'],
      ['96〜100', 'クリティカル'],
      ['1〜5', '-'],
    ]);
    expect(blocks[10].header, isFalse);
    // 表や注意書きの中の語も検索に当たる。「～」はどちらの字でもよい。
    for (final query in ['クリティカル', '失敗', '96～100', '96〜100']) {
      expect(book.sections.single.matches(ruleSearchWords(query)), isTrue);
    }
  });

  test('検索は語をすべて含む見出しに当たる', () {
    final book = RuleBook.parse('コンテンツ', '''* ''❖1.2 町エリア❖''
「全滅」してしまった場合、蘇生費として32ジルダ消費。
* ''❖1.3 戦闘エリア❖''
蘇生されます。
''');
    final words = ruleSearchWords('全滅　蘇生');
    expect(words, ['全滅', '蘇生']);
    expect(book.sections.where((s) => s.matches(words)).map((s) => s.title), [
      '1.2 町エリア',
    ]);
  });

  test('同梱のルールの本はどれも読める', () {
    for (final source in ruleBookSources) {
      final book = RuleBook.parse(
        source.title,
        File(source.asset).readAsStringSync(),
      );
      expect(book.sections, isNotEmpty, reason: source.title);
      for (final s in book.sections) {
        expect(s.title, isNot(contains("''")), reason: s.title);
        expect(s.title, isNot(contains('[#')), reason: s.title);
        expect(s.title, isNot(contains('❖')), reason: s.title);
      }
    }
    final battle = RuleBook.parse(
      '戦闘',
      File('assets/rules/03_battle.txt').readAsStringSync(),
    );
    expect(battle.sections.first.title, '1.1 戦闘について');
    expect(battle.sections.any((s) => s.title == '3.1 接近グループについて'), isTrue);
  });

  test('同梱のルールの本は、表の列がそろい、書き方の記号が残っていない', () {
    for (final MapEntry(key: title, value: book) in _bundledBooks().entries) {
      for (final section in book.sections) {
        final where = '$title ${section.title}';
        expect(section.blocks, isNotEmpty, reason: where);
        for (final block in section.blocks) {
          final reason = '$where: ${block.text}';
          expect(block.text.trim(), isNotEmpty, reason: reason);
          for (final row in block.rows) {
            expect(row, hasLength(block.rows.first.length), reason: reason);
          }
          if (block.kind == RuleBlockKind.data) continue;
          expect(block.text, isNot(contains('|')), reason: reason);
          expect(block.text, isNot(contains("''")), reason: reason);
        }
      }
    }
  });

  test('「→」の参照先の見出しがある', () {
    final books = _bundledBooks();
    final reference = RegExp(r'（→([^）]+)）');
    // 「コンテンツ」1.3 / 7.3 の形。本の名前が無ければ、同じ本か、直前と同じ本。
    final target = RegExp(r'^(?:「(.+)」)?(\d+\.\d+)$');
    var count = 0;
    for (final MapEntry(key: title, value: book) in books.entries) {
      for (final section in book.sections) {
        for (final match in reference.allMatches(section.plainText)) {
          var name = title;
          for (final part in match.group(1)!.split('、')) {
            final reason = '$title ${section.title}: $part';
            final found = target.firstMatch(part);
            expect(found, isNotNull, reason: reason);
            name = found!.group(1) ?? name;
            expect(
              books[name]?.sections.map((s) => s.title.split(' ').first),
              contains(found.group(2)),
              reason: reason,
            );
            count++;
          }
        }
      }
    }
    expect(count, greaterThan(20));
  });
}

/// アプリに入っているルールの本。
Map<String, RuleBook> _bundledBooks() => {
  for (final source in ruleBookSources)
    source.title: RuleBook.parse(
      source.title,
      File(source.asset).readAsStringSync(),
    ),
};
