import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/clipboard.dart';
import '../widgets/data/data_text_view.dart';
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
    if (query.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce?.cancel();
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
    setState(() {
      _loadingResult = true;
      _resultText = null;
    });

    try {
      final text = await widget.session.database.text(name);
      if (!mounted) return;
      setState(() => _resultText = text ?? '「$name」は見つかりませんでした');
    } catch (e) {
      debugPrint('fetchSkillText error: $e');
      if (!mounted) return;
      setState(() => _resultText = _errorText(e));
    } finally {
      if (mounted) setState(() => _loadingResult = false);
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
                  Flexible(child: _ResultCard(text: _resultText!)),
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
        decoration: glassCard(opacity: 0.8),
        child: const Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('🍓', style: TextStyle(fontSize: 30)),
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

/// 検索結果の文章。長いときはスクロールし、長押しやボタンでコピーできる。
class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: glassCard(opacity: 0.92),
      child: Stack(
        children: [
          // 文章が短いときはその高さに、長いときは画面に収まる高さでスクロールする。
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
            child: GestureDetector(
              onLongPress: () => copyToClipboard(context, text),
              child: DataTextView(text: text),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: IconButton(
              tooltip: 'コピー',
              icon: const Icon(Icons.content_copy_rounded, size: 18, color: AppColors.inkSoft),
              onPressed: () => copyToClipboard(context, text),
            ),
          ),
        ],
      ),
    );
  }
}

/// 候補の一覧（タップで検索、長押しで名前をコピー）。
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
