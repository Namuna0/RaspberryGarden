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
}
