import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/clipboard.dart';
import '../widgets/data/data_card.dart';
import '../widgets/garden_ornament.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';

/// データ検索。名前を入れると候補が出て、選ぶと文章を表示する。
class DatabasePage extends StatefulWidget {
  const DatabasePage({super.key, required this.session, this.onOpenMenu});

  final AppSession session;

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  @override
  State<DatabasePage> createState() => _DatabasePageState();
}

class _DatabasePageState extends State<DatabasePage> {
  static const _suggestDelay = Duration(milliseconds: 300);

  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();

  List<String> _suggestions = [];
  String? _resultText;
  bool _loadingResult = false;
  Timer? _debounce;

  /// 文章を読みに行った回数。続けて選んだとき、あとから届いた前の返事は出さない。
  int _entryRequest = 0;

  @override
  void initState() {
    super.initState();
    _searchCtrl.addListener(_onTextChanged);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  /// 入力が止まってから候補を取りに行く。
  void _onTextChanged() {
    final query = _searchCtrl.text;
    // 入力が変わったら、前の入力で待っていた分は取りに行かない。
    _debounce?.cancel();
    if (query.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce = Timer(_suggestDelay, () => _fetchSuggestions(query));
  }

  Future<void> _fetchSuggestions(String query) async {
    try {
      final results = await widget.session.database.suggest(query);
      if (!mounted) return;
      // 取りに行っている間に入力が変わっていたら、古い候補は捨てる。
      if (_searchCtrl.text == query) {
        setState(() => _suggestions = results);
      }
    } catch (e) {
      debugPrint('fetchSuggestions error: $e');
    }
  }

  Future<void> _onSearch() async {
    final query = _searchCtrl.text.trim();
    if (query.isEmpty) return;
    setState(() => _suggestions = []);
    await _showEntry(query);
  }

  Future<void> _showEntry(String name) async {
    final request = ++_entryRequest;
    setState(() {
      _loadingResult = true;
      _resultText = null;
    });

    // 待っている間に別の名前を選んでいたら、この返事は古いので出さない（読み込み中の印も、新しい方に任せる）。
    bool current() => mounted && request == _entryRequest;

    try {
      final text = await widget.session.database.text(name);
      if (!current()) return;
      setState(() => _resultText = text ?? '「$name」は見つかりませんでした');
    } catch (e) {
      debugPrint('fetchSkillText error: $e');
      if (!current()) return;
      setState(() => _resultText = _errorText(e));
    } finally {
      if (current()) setState(() => _loadingResult = false);
    }
  }

  String _errorText(Object e) {
    if (e is ApiException) return e.message;
    return '通信できませんでした';
  }

  @override
  Widget build(BuildContext context) {
    final hasContent = _loadingResult || _resultText != null || _suggestions.isNotEmpty;

    return GardenPage(
      header: PageHeader(
        title: 'データ検索',
        icon: Icons.auto_stories_rounded,
        onMenu: widget.onOpenMenu,
      ),
      headerGap: 10,
      body: !hasContent
          ? const _EmptyHint()
          : Column(
              mainAxisAlignment: MainAxisAlignment.end,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_loadingResult)
                  const Padding(
                    padding: EdgeInsets.all(16),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_resultText != null)
                  Flexible(child: DataCard(text: _resultText!)),
                if (_suggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _SuggestionChips(
                    names: _suggestions,
                    onTap: _showEntry,
                  ),
                ],
                const SizedBox(height: 10),
              ],
            ),
      footer: [
        PillInputBar(
          controller: _searchCtrl,
          focusNode: _focusNode,
          hintText: 'データを検索',
          buttonIcon: Icons.search_rounded,
          textInputAction: TextInputAction.search,
          onSubmit: _onSearch,
        ),
      ],
    );
  }
}

/// まだ何も検索していないときの案内。
class _EmptyHint extends StatelessWidget {
  const _EmptyHint();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 18),
        decoration: glassCard(opacity: 0.94),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GardenSprig(width: 74),
            SizedBox(height: 6),
            Text(
              'スキル・アイテム・エネミーなど、\n調べたい名前を入力してください。',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.inkSoft, fontSize: 13, height: 1.6),
            ),
          ],
        ),
      ),
    );
  }
}

class _SuggestionChips extends StatelessWidget {
  const _SuggestionChips({required this.names, required this.onTap});

  final List<String> names;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: glassCard(),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final name in names)
            Material(
              color: Colors.white,
              shape: const StadiumBorder(side: BorderSide(color: AppColors.blush, width: 1.5)),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: () => onTap(name),
                onLongPress: () => copyToClipboard(context, name),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Text(
                    name,
                    style: const TextStyle(fontSize: 13, color: AppColors.raspberry, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
