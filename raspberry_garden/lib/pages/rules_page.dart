import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/rulebook.dart';
import '../theme/app_theme.dart';
import '../widgets/garden_popup.dart';
import '../widgets/garden_ornament.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 同梱のルールの本を読み込む。
Future<List<RuleBook>> loadBundledRuleBooks([AssetBundle? bundle]) async {
  final source = bundle ?? rootBundle;
  return [
    for (final book in ruleBookSources)
      RuleBook.parse(book.title, await source.loadString(book.asset)),
  ];
}

/// ルール。本ごとのタブ・目次・全部の本からの検索で読む。
class RulesPage extends StatefulWidget {
  const RulesPage({
    super.key,
    this.onOpenMenu,
    this.load = loadBundledRuleBooks,
  });

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  /// ルールの本を読み込む（テストでは差し替える）。
  final Future<List<RuleBook>> Function() load;

  @override
  State<RulesPage> createState() => _RulesPageState();
}

class _RulesPageState extends State<RulesPage> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _scroll = ScrollController();

  List<RuleBook>? _books;
  Object? _error;
  int _book = 0;

  /// 開いている本の見出しの位置（目次から飛ぶのに使う）。
  final Map<int, GlobalKey> _sectionKeys = {};

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(() => setState(() {}));
    _reload();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    setState(() => _error = null);
    try {
      final books = await widget.load();
      if (!mounted) return;
      setState(() => _books = books);
    } catch (e) {
      debugPrint('rules load error: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  List<String> get _words => ruleSearchWords(_searchCtrl.text);

  void _openBook(int index) {
    if (index == _book) return;
    setState(() {
      _book = index;
      _sectionKeys.clear();
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  /// 本と見出しを開いて、その見出しまで送る。検索中なら検索を終える。
  void _jump(int book, int section) {
    _searchFocus.unfocus();
    setState(() {
      _searchCtrl.clear();
      if (book != _book) {
        _book = book;
        _sectionKeys.clear();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scroll.hasClients) _scroll.jumpTo(0);
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _ensureVisible(section, 0),
      );
    });
  }

  /// 見出しが組み立てられるまで少しずつ送って、見えるところへ出す。
  void _ensureVisible(int section, int tries) {
    if (!mounted) return;
    final target = _sectionKeys[section]?.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
      return;
    }
    if (tries > 40 || !_scroll.hasClients) return;
    final position = _scroll.position;
    if (position.pixels >= position.maxScrollExtent) return;
    _scroll.jumpTo(
      (position.pixels + position.viewportDimension).clamp(
        0,
        position.maxScrollExtent,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _ensureVisible(section, tries + 1),
    );
  }

  Future<void> _showContents() async {
    final books = _books;
    if (books == null) return;
    final chosen = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => RuleContentsSheet(
        book: books[_book],
        onChoose: (index) => Navigator.of(sheetContext).pop(index),
      ),
    );
    if (chosen != null && mounted) _jump(_book, chosen);
  }

  @override
  Widget build(BuildContext context) {
    return GardenPage(
      header: PageHeader(
        title: 'ルール',
        icon: Icons.menu_book_rounded,
        onMenu: widget.onOpenMenu,
      ),
      body: _body(),
      footer: [const SizedBox(height: 8), _searchBar()],
    );
  }

  Widget _body() {
    final books = _books;
    if (books == null) {
      return Center(
        child: _error == null
            ? const CircularProgressIndicator()
            : Container(
                padding: const EdgeInsets.all(16),
                decoration: descriptionCard(),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('ルールを読み込めませんでした。'),
                    TextButton(
                      onPressed: _reload,
                      child: const Text('もう一度読み込む'),
                    ),
                  ],
                ),
              ),
      );
    }
    final words = _words;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (words.isEmpty) ...[
          _BookTabs(
            titles: [for (final b in books) b.title],
            selected: _book,
            onSelect: _openBook,
          ),
          const SizedBox(height: 8),
        ],
        Expanded(
          child: Container(
            decoration: descriptionCard(),
            clipBehavior: Clip.antiAlias,
            child: words.isEmpty
                ? _bookView(books[_book])
                : _searchView(books, words),
          ),
        ),
      ],
    );
  }

  Widget _bookView(RuleBook book) {
    return SelectionArea(
      child: ListView.builder(
        key: ValueKey(book.title),
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(17, 4, 17, 24),
        itemCount: book.sections.length,
        itemBuilder: (context, i) {
          final section = book.sections[i];
          final key = _sectionKeys.putIfAbsent(i, GlobalKey.new);
          return RuleSectionView(key: key, section: section);
        },
      ),
    );
  }

  Widget _searchView(List<RuleBook> books, List<String> words) {
    final hits = [
      for (var b = 0; b < books.length; b++)
        for (final s in books[b].sections)
          if (s.matches(words)) (book: b, section: s),
    ];
    if (hits.isEmpty) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            '見つかりませんでした。',
            style: TextStyle(color: AppColors.inkSoft),
          ),
        ),
      );
    }
    return SelectionArea(
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        itemCount: hits.length + 1,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '${hits.length}件',
                style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
              ),
            );
          }
          final hit = hits[i - 1];
          return RuleSectionView(
            section: hit.section,
            highlight: words,
            showBook: true,
            onOpen: () => _jump(hit.book, hit.section.index),
          );
        },
      ),
    );
  }

  Widget _searchBar() {
    final searching = _searchCtrl.text.isNotEmpty;
    return Material(
      color: Colors.transparent,
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.only(left: 16, right: 4),
              decoration: glassButton(radius: 28, opacity: 0.95),
              child: Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    color: AppColors.inkSoft,
                    size: 20,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: TextField(
                      controller: _searchCtrl,
                      focusNode: _searchFocus,
                      textInputAction: TextInputAction.search,
                      style: TextStyle(
                        color: AppColors.ink,
                        fontSize: 15,
                      ),
                      decoration: InputDecoration(
                        hintText: 'ルールを検索（例：全滅 蘇生）',
                        hintStyle: TextStyle(color: AppColors.inkSoft),
                        border: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                  if (searching)
                    IconButton(
                      tooltip: '検索をやめる',
                      onPressed: () {
                        _searchCtrl.clear();
                        _searchFocus.unfocus();
                      },
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppColors.inkSoft,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Ink(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: AppColors.gradient,
            ),
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _books == null ? null : _showContents,
              child: const Tooltip(
                message: '目次',
                child: Icon(Icons.toc_rounded, color: AppColors.onAccent, size: 24),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 本を選ぶタブ。
class _BookTabs extends StatelessWidget {
  const _BookTabs({
    required this.titles,
    required this.selected,
    required this.onSelect,
  });

  final List<String> titles;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    // 標準では高さ40のカプセルにし、文字を拡大したときは両端の丸みも合わせて広げる。
    final height = math.max(40.0, 16 + MediaQuery.textScalerOf(context).scale(14) * 1.5);
    final radius = height / 2;
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: titles.length,
        separatorBuilder: (_, _) => const SizedBox(width: 6),
        itemBuilder: (context, i) {
          final on = i == selected;
          return Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(radius),
              onTap: () => onSelect(i),
              child: Ink(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: on
                    ? BoxDecoration(
                        gradient: AppColors.gradient,
                        borderRadius: BorderRadius.circular(radius),
                      )
                    : glassButton(radius: radius),
                child: Center(
                  child: Text(
                    titles[i],
                    style: TextStyle(
                      color: on ? AppColors.onAccent : AppColors.ink,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 見出しひとつ分の表示。
class RuleSectionView extends StatelessWidget {
  const RuleSectionView({
    super.key,
    required this.section,
    this.highlight = const [],
    this.showBook = false,
    this.onOpen,
  });

  final RuleSection section;

  /// 色を付ける語（検索の語）。
  final List<String> highlight;

  /// 見出しの上に本の名前を出す（検索の結果で使う）。
  final bool showBook;

  /// 「この節を開く」で本の中のこの見出しへ飛ぶ。
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final chapter = section.level <= 1;
    final headingStyle = TextStyle(
      color: chapter ? AppColors.raspberry : AppColors.ink,
      fontSize: chapter ? 17.5 : 15.5,
      fontWeight: FontWeight.bold,
      height: 1.4,
    );
    return Padding(
      padding: EdgeInsets.only(top: chapter ? 16 : 12, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showBook)
            Text(
              section.book,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
            ),
          // 章は花の罫線で、節は小さなしおりで区切る。
          if (chapter) ...[
            Text.rich(
              highlightSpan(section.title, highlight, headingStyle),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const GardenDivider(),
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: EdgeInsets.only(top: 2, right: 5),
                  child: Icon(Icons.bookmark_rounded, size: 17, color: AppColors.raspberryLight),
                ),
                Expanded(child: Text.rich(highlightSpan(section.title, highlight, headingStyle))),
              ],
            ),
          const SizedBox(height: 6),
          for (final block in section.blocks) _block(context, block),
          if (onOpen != null)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: onOpen,
                icon: const Icon(Icons.menu_book_rounded, size: 18),
                label: const Text('この節を開く'),
              ),
            ),
        ],
      ),
    );
  }

  /// 左に印（花・番号・※）を置き、文は印の右でそろえて折り返す。印は1行目の高さの中央に合わせる。
  Widget _marked(BuildContext context, Widget mark, TextSpan text) {
    final style = text.style!;
    final line =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          constraints: BoxConstraints(minWidth: 20, minHeight: line),
          alignment: Alignment.center,
          margin: const EdgeInsets.only(right: 6),
          child: mark,
        ),
        Expanded(child: Text.rich(text)),
      ],
    );
  }

  Widget _block(BuildContext context, RuleBlock block) {
    final body = TextStyle(color: AppColors.ink, fontSize: 14.5, height: 1.75);
    switch (block.kind) {
      case RuleBlockKind.heading:
        final top = block.level <= 1;
        return Padding(
          padding: EdgeInsets.only(top: top ? 8 : 4, bottom: 4),
          child: _marked(
            context,
            Icon(
              top ? Icons.local_florist_rounded : Icons.circle_outlined,
              size: top ? 15 : 9,
              color: AppColors.raspberry,
            ),
            highlightSpan(
              block.text,
              highlight,
              body.copyWith(
                fontSize: top ? 15 : 14.5,
                height: 1.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        );
      case RuleBlockKind.step:
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: _marked(
            context,
            _stepMark(context, block.number),
            termSpan(block.text, highlight, body),
          ),
        );
      case RuleBlockKind.note:
        final note = body.copyWith(fontSize: 13.5, height: 1.65);
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _marked(
            context,
            Text('※', style: note.copyWith(color: AppColors.raspberry)),
            highlightSpan(block.text, highlight, note),
          ),
        );
      case RuleBlockKind.table:
        return Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 12),
          child: RuleTable(block: block, highlight: highlight),
        );
      case RuleBlockKind.text:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text.rich(highlightSpan(block.text, highlight, body)),
        );
      case RuleBlockKind.bullet:
        return Padding(
          padding: EdgeInsets.only(left: 4 + (block.level - 1) * 16, bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: EdgeInsets.only(top: 1, right: 6),
                child: Text(
                  '•',
                  style: TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 14,
                    height: 1.6,
                  ),
                ),
              ),
              Expanded(child: Text.rich(termSpan(block.text, highlight, body))),
            ],
          ),
        );
      case RuleBlockKind.data:
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          decoration: BoxDecoration(
            color: AppColors.blush.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(12),
            border: Border(
              left: BorderSide(color: AppColors.raspberryLight, width: 3),
            ),
          ),
          child: Text.rich(
            highlightSpan(
              block.text,
              highlight,
              body.copyWith(fontSize: 13, height: 1.5),
            ),
          ),
        );
    }
  }
}

/// 手順の番号の丸。
Widget _stepMark(BuildContext context, String number) {
  final size = MediaQuery.textScalerOf(context).scale(20);
  return Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.blush),
    child: Text(
      number,
      style: TextStyle(
        color: AppColors.raspberry,
        fontSize: 12,
        height: 1.2,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

/// ルールの表。
class RuleTable extends StatelessWidget {
  const RuleTable({super.key, required this.block, this.highlight = const []});

  final RuleBlock block;

  /// 色を付ける語（検索の語）。
  final List<String> highlight;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.5);
    final columns = block.rows.first.length;
    // 列ごとの、折り返さずに入る幅。
    final wanted = List.filled(columns, 0.0);
    for (final (i, row) in block.rows.indexed) {
      for (var c = 0; c < columns; c++) {
        final text = _cellSpan(row[c], style, header: block.header && i == 0);
        final width = TextPainter.computeMaxIntrinsicWidth(
          text: TextSpan(
            style: DefaultTextStyle.of(context).style,
            children: [text],
          ),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        );
        wanted[c] = math.max(wanted[c], width.ceilToDouble() + 2 * _padding);
      }
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final widths = ruleColumnWidths(wanted, constraints.maxWidth - 2);
        return Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: AppColors.petal.withValues(alpha: 0.5),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.blush),
          ),
          child: Table(
            columnWidths: {
              for (var c = 0; c < columns; c++) c: FixedColumnWidth(widths[c]),
            },
            defaultVerticalAlignment: TableCellVerticalAlignment.middle,
            border: TableBorder(
              horizontalInside: BorderSide(color: AppColors.blush),
            ),
            children: [
              for (final (i, row) in block.rows.indexed)
                _row(row, style, header: block.header && i == 0),
            ],
          ),
        );
      },
    );
  }

  TableRow _row(List<String> row, TextStyle style, {required bool header}) =>
      TableRow(
        decoration: header ? BoxDecoration(color: AppColors.blush) : null,
        children: [
          for (final cell in row)
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: _padding,
                vertical: 6,
              ),
              child: Text.rich(_cellSpan(cell, style, header: header)),
            ),
        ],
      );

  /// セルの左右の余白。
  static const _padding = 9.0;

  TextSpan _cellSpan(String cell, TextStyle style, {required bool header}) =>
      highlightSpan(
        cell,
        highlight,
        header ? style.copyWith(fontWeight: FontWeight.bold) : style,
      );
}

/// 表の列の幅。全部入るなら、余りは最後の列へ。入らなければ、短い列はそのままにして、長い列で残りを分ける。
List<double> ruleColumnWidths(List<double> wanted, double available) {
  final widths = [...wanted];
  final long = [for (var c = 0; c < wanted.length; c++) c];
  var rest = available;
  while (long.isNotEmpty) {
    final share = rest / long.length;
    final short = long.where((c) => wanted[c] <= share).toList();
    if (short.isEmpty) break;
    for (final c in short) {
      rest -= wanted[c];
      long.remove(c);
    }
  }
  if (long.isEmpty) {
    widths.last += rest;
    return widths;
  }
  // 長さに合わせて分ける。差は2倍までにして、狭すぎる列を作らない。
  final least = long.map((c) => wanted[c]).reduce(math.min);
  final weights = {for (final c in long) c: math.min(wanted[c], least * 2)};
  final total = weights.values.reduce((a, b) => a + b);
  for (final c in long) {
    widths[c] = rest * weights[c]! / total;
  }
  return widths;
}

/// 「言葉：説明」の文は、言葉を太くする。
TextSpan termSpan(String text, List<String> words, TextStyle style) {
  final colon = text.indexOf('：');
  if (colon <= 0 || colon > 30 || text.substring(0, colon).contains('。')) {
    return highlightSpan(text, words, style);
  }
  return TextSpan(
    style: style,
    children: [
      highlightSpan(
        text.substring(0, colon),
        words,
        style.copyWith(fontWeight: FontWeight.bold),
      ),
      highlightSpan(text.substring(colon), words, style),
    ],
  );
}

/// 語に色を付けた文。大文字小文字は区別しない。
TextSpan highlightSpan(String text, List<String> words, TextStyle style) {
  final targets = words
      .where((w) => w.isNotEmpty)
      .map((w) => w.toLowerCase())
      .toList();
  if (targets.isEmpty) return TextSpan(text: text, style: style);
  final lower = text.toLowerCase();
  final spans = <TextSpan>[];
  var start = 0;
  while (start < text.length) {
    var hit = -1;
    var length = 0;
    for (final w in targets) {
      final at = lower.indexOf(w, start);
      if (at >= 0 &&
          (hit < 0 || at < hit || (at == hit && w.length > length))) {
        hit = at;
        length = w.length;
      }
    }
    if (hit < 0) {
      spans.add(TextSpan(text: text.substring(start)));
      break;
    }
    if (hit > start) spans.add(TextSpan(text: text.substring(start, hit)));
    spans.add(
      TextSpan(
        text: text.substring(hit, hit + length),
        style: TextStyle(
          backgroundColor: AppColors.blush,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    start = hit + length;
  }
  return TextSpan(style: style, children: spans);
}

/// 目次。開いている本の見出しを並べる。
class RuleContentsSheet extends StatelessWidget {
  const RuleContentsSheet({
    super.key,
    required this.book,
    required this.onChoose,
  });

  final RuleBook book;
  final ValueChanged<int> onChoose;

  @override
  Widget build(BuildContext context) {
    final height = MediaQuery.of(context).size.height * 0.7;
    return SafeArea(
      child: GardenPopup(
        height: height,
        margin: const EdgeInsets.all(8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                '目次：${book.title}',
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: book.sections.length,
                itemBuilder: (context, i) {
                  final section = book.sections[i];
                  final chapter = section.level <= 1;
                  return InkWell(
                    onTap: () => onChoose(i),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        chapter ? 20 : 36,
                        10,
                        20,
                        10,
                      ),
                      child: Text(
                        section.title,
                        style: TextStyle(
                          color: chapter ? AppColors.raspberry : AppColors.ink,
                          fontSize: chapter ? 15 : 14,
                          fontWeight: chapter
                              ? FontWeight.bold
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
