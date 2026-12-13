/// ルールの本（基本・コンテンツ・戦闘・キャラクター・用語）。
/// 元の文はWikiの書き方（PukiWiki）のまま assets/rules/ に置き、読み込むときに組み立てる。
library;

/// アプリに同梱しているルールの本。並びはタブの左から右の順。
const ruleBookSources = [
  (title: '基本', asset: 'assets/rules/01_basic.txt'),
  (title: 'コンテンツ', asset: 'assets/rules/02_contents.txt'),
  (title: '戦闘', asset: 'assets/rules/03_battle.txt'),
  (title: 'キャラクター', asset: 'assets/rules/04_character.txt'),
  (title: '用語', asset: 'assets/rules/05_terms.txt'),
];

class RuleBook {
  const RuleBook({required this.title, required this.sections});

  final String title;
  final List<RuleSection> sections;

  /// Wikiの書き方の文から本を組み立てる。
  factory RuleBook.parse(String title, String source) {
    final sections = <RuleSection>[];
    String? heading;
    var level = 1;
    var blocks = <RuleBlock>[];
    final paragraph = <String>[];
    final pre = <String>[];

    void flush() {
      if (paragraph.isNotEmpty) {
        blocks.add(RuleBlock(RuleBlockKind.text, paragraph.join('\n')));
        paragraph.clear();
      }
      if (pre.isNotEmpty) {
        blocks.add(RuleBlock(RuleBlockKind.data, pre.join('\n')));
        pre.clear();
      }
    }

    void close() {
      flush();
      if (heading != null || blocks.isNotEmpty) {
        sections.add(
          RuleSection(
            book: title,
            index: sections.length,
            title: heading ?? title,
            level: level,
            blocks: blocks,
          ),
        );
      }
      blocks = <RuleBlock>[];
    }

    for (final raw in source.replaceAll('\r\n', '\n').split('\n')) {
      // 見出しと箇条書きは元の文で見分ける（&#42; や &#45; は記号の説明の文字）。
      final head = _headingPattern.firstMatch(raw);
      if (head != null) {
        close();
        level = head.group(1)!.length;
        heading = _cleanHeading(_decode(head.group(2)!));
        continue;
      }
      final line = _decode(raw);
      if (line.trim() == '#contents') continue;
      if (line.trim().isEmpty) {
        flush();
        continue;
      }
      if (line.startsWith(' ')) {
        // 行頭が空白の行は、データの文（スキルやアイテムの例）としてまとめる。
        if (paragraph.isNotEmpty) flush();
        pre.add(line.substring(1));
        continue;
      }
      if (pre.isNotEmpty) flush();
      final bullet = _bulletPattern.firstMatch(raw);
      if (bullet != null) {
        if (paragraph.isNotEmpty) flush();
        blocks.add(
          RuleBlock(RuleBlockKind.bullet, _decode(bullet.group(1)!).trim()),
        );
        continue;
      }
      paragraph.add(line.trimRight());
    }
    close();
    return RuleBook(title: title, sections: sections);
  }

  /// 見出し: 「* &size(16){''❖1.1 ダイスについて❖''}; [#pa42a7b8]」など。
  static final _headingPattern = RegExp(r'^(\*{1,3})\s*(.*)$');
  static final _bulletPattern = RegExp(r'^-+\s*(.*)$');

  static String _cleanHeading(String text) {
    var t = text;
    t = t.replaceAll(RegExp(r'\[#\w+\]'), '');
    t = t.replaceAll(RegExp(r'&size\(\d+\)\{'), '');
    t = t.replaceAll("''", '');
    t = t.replaceAll(RegExp(r'\}\s*;'), '');
    t = t.replaceAll(RegExp('[❖◆]'), '');
    return t.replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Wikiの文字参照（&#45; など）を文字に戻す。
  /// 飾りの「❖」と区切り線の「―」はアプリの文字（Zen Maru Gothic）に無いので、
  /// 同じ文字の形で出せる「◆」「─」にする。
  static String _decode(String line) => line
      .replaceAllMapped(
        RegExp(r'&#(\d+);'),
        (m) => String.fromCharCode(int.parse(m.group(1)!)),
      )
      .replaceAll('❖', '◆')
      .replaceAll('―', '─');
}

/// 見出しひとつ分。
class RuleSection {
  const RuleSection({
    required this.book,
    required this.index,
    required this.title,
    required this.level,
    required this.blocks,
  });

  /// どの本の見出しか（タブの名前）。
  final String book;

  /// 本の中での順番。
  final int index;

  /// 「1.1 ダイスについて」など（❖ は外す）。
  final String title;

  /// 1 が章、2 がその下の節。
  final int level;
  final List<RuleBlock> blocks;

  /// 検索に使う文（見出しと本文）。
  String get plainText => [title, for (final b in blocks) b.text].join('\n');

  /// 語がすべて含まれていれば当たり。大文字小文字は区別しない。
  bool matches(List<String> words) {
    final text = plainText.toLowerCase();
    return words.every((w) => text.contains(w.toLowerCase()));
  }
}

enum RuleBlockKind {
  /// ふつうの文。
  text,

  /// 「- 」で始まる箇条書き。
  bullet,

  /// 行頭が空白の、スキルやアイテムのデータの文。
  data,
}

class RuleBlock {
  const RuleBlock(this.kind, this.text);

  final RuleBlockKind kind;
  final String text;
}

/// 検索の文字列を語に分ける（全角の空白でも分ける）。
List<String> ruleSearchWords(String query) =>
    query.split(RegExp(r'[\s　]+')).where((w) => w.isNotEmpty).toList();
