import 'dart:async';
import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../routes/application_api.dart';
import '../routes/white_fade.dart';
import '../theme/app_theme.dart';
import '../widgets/data_text_view.dart';
import '../widgets/page_header.dart';
import '../widgets/pill_input_bar.dart';
import '../widgets/ui_helpers.dart';

class DatabaseSearcher extends StatefulWidget {
  const DatabaseSearcher({super.key, this.onOpenMenu});

  /// 見出しのメニューボタンで、横のメニューを開く。
  final VoidCallback? onOpenMenu;

  @override
  State<DatabaseSearcher> createState() => _DatabaseSearcherState();
}

class _DatabaseSearcherState extends State<DatabaseSearcher>
    with SingleTickerProviderStateMixin {
  late final AnimationController _fade;
  final _searchCtrl = TextEditingController();
  final _focusNode = FocusNode();

  List<String> _suggestions = [];
  String? _resultText;
  bool _loadingResult = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );

    _searchCtrl.addListener(_onTextChanged);

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _fade.reverse().timeout(const Duration(milliseconds: 500));
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _fade.dispose();
    _searchCtrl.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onTextChanged() {
    final query = _searchCtrl.text;
    if (query.isEmpty) {
      setState(() => _suggestions = []);
      return;
    }
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 300), () {
      _fetchSuggestions(query);
    });
  }

  Future<void> _fetchSuggestions(String query) async {
    try {
      final results = await fetchSkillSuggestions(
        baseUrl: AppConfig.baseUrl,
        apiKey: AppConfig.apiKey,
        query: query,
      );
      if (!mounted) return;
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
    await _searchByQuery(query);
  }

  Future<void> _searchByQuery(String query) async {
    setState(() {
      _loadingResult = true;
      _resultText = null;
    });

    try {
      final text = await fetchSkillText(
        baseUrl: AppConfig.baseUrl,
        apiKey: AppConfig.apiKey,
        id: query,
      );
      if (!mounted) return;
      setState(() => _resultText = text ?? '「$query」は見つかりませんでした');
    } catch (e) {
      debugPrint('fetchSkillText error: $e');
      if (!mounted) return;
      setState(() => _resultText = 'エラーが発生しました: $e');
    } finally {
      if (mounted) setState(() => _loadingResult = false);
    }
  }

  Widget _buildResult() {
    final text = _resultText!;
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

  Widget _buildSuggestions() {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: glassCard(),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: _suggestions.map((s) {
          return Material(
            color: Colors.white,
            shape: const StadiumBorder(side: BorderSide(color: AppColors.blush, width: 1.5)),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => _searchByQuery(s),
              onLongPress: () => copyToClipboard(context, s),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                child: Text(s, style: const TextStyle(fontSize: 13, color: AppColors.raspberry, fontWeight: FontWeight.bold)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildEmpty() {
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

  @override
  Widget build(BuildContext context) {
    final hasContent = _loadingResult || _resultText != null || _suggestions.isNotEmpty;

    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/main.png', fit: BoxFit.cover),
          Padding(
            padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PageHeader(title: 'データ検索', icon: Icons.auto_stories_rounded, onMenu: widget.onOpenMenu),
                    const SizedBox(height: 10),
                    Expanded(
                      child: !hasContent
                          ? _buildEmpty()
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
                                  Flexible(child: _buildResult()),
                                if (_suggestions.isNotEmpty) ...[
                                  const SizedBox(height: 8),
                                  _buildSuggestions(),
                                ],
                                const SizedBox(height: 10),
                              ],
                            ),
                    ),
                    Material(
                      color: Colors.transparent,
                      child: PillInputBar(
                        controller: _searchCtrl,
                        focusNode: _focusNode,
                        hintText: 'データを検索',
                        buttonIcon: Icons.search_rounded,
                        textInputAction: TextInputAction.search,
                        onSubmit: _onSearch,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          WhiteFadeOverlay(animation: _fade, curve: Curves.easeOut),
        ],
      ),
    );
  }
}
