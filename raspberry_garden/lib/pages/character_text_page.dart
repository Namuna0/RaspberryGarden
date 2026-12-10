import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/character.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/character/character_text_view.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 表示する見出しと、読み込む API の経路の組。
class CharacterSection {
  const CharacterSection(this.label, this.path);

  final String label;
  final String path;
}

/// キャラクターの表示画面（ステータス・装備・所有品）。チャットは使わず、API の文章を表示する。
class CharacterTextPage extends StatefulWidget {
  const CharacterTextPage({
    super.key,
    required this.session,
    required this.title,
    required this.icon,
    required this.sections,
    this.pageable = false,
    this.active = false,
    this.onOpenMenu,
    this.onGoLogin,
  });

  final AppSession session;
  final String title;
  final IconData icon;
  final List<CharacterSection> sections;

  /// 所有品のように、ページを切り替えられるか。
  final bool pageable;

  /// 今この画面が表示されているか。表示になったとき読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;

  /// 未ログインのときに出す「ログイン画面へ」の動き。
  final VoidCallback? onGoLogin;

  @override
  State<CharacterTextPage> createState() => _CharacterTextPageState();
}

class _CharacterTextPageState extends State<CharacterTextPage> {
  static const _maxPage = 999;

  bool _loading = false;
  bool _loaded = false;
  String? _error;

  /// 未ログインのときは true（ログイン画面への案内を出す）。
  bool _needsLogin = false;

  /// 利用者が選んだページ（所有品）。null のときは Bot が覚えている今のページ。
  int? _requestedPage;

  /// 見出しの経路ごとに読んだ結果。
  Map<String, CharacterText> _results = {};

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant CharacterTextPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // IndexedStack で先に作られているため、表示に切り替わったときに読み直す（ログイン後の反映）。
    if (widget.active && !oldWidget.active) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
      _needsLogin = false;
    });

    try {
      final entries = await Future.wait(widget.sections.map((s) async {
        final text = await widget.session.character.text(
          path: s.path,
          me: widget.session.userId,
          page: widget.pageable ? _requestedPage : null,
        );
        return MapEntry(s.path, text);
      }));
      if (!mounted) return;
      setState(() {
        _results = Map.fromEntries(entries);
        _loaded = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _needsLogin = e.statusCode == 409;
      });
    } catch (e) {
      debugPrint('character load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String get _name => _results.isEmpty ? '' : _results.values.first.name;

  /// 今表示しているページ番号。選んだ番号があればそれ、無ければ文章の「✥ページN」、それも無ければ 1。
  int get _shownPage {
    if (_requestedPage != null) return _requestedPage!;
    for (final text in _results.values) {
      final page = text.page;
      if (page != null) return page;
    }
    return 1;
  }

  void _turnPage(int delta) {
    setState(() => _requestedPage = (_shownPage + delta).clamp(1, _maxPage).toInt());
    _load();
  }

  Widget _toolbar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
      decoration: glassCard(radius: 18, opacity: 0.94),
      child: Row(
        children: [
          Icon(Icons.person_rounded, size: 18, color: AppColors.raspberry.withValues(alpha: 0.8)),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _name.isEmpty ? 'キャラクター未選択' : _name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold),
            ),
          ),
          if (widget.pageable && _loaded) ...[
            IconButton(
              tooltip: '前のページ',
              onPressed: _shownPage > 1 && !_loading ? () => _turnPage(-1) : null,
              icon: const Icon(Icons.chevron_left_rounded, color: AppColors.raspberry),
            ),
            Text('ページ $_shownPage', style: const TextStyle(color: AppColors.ink, fontSize: 13)),
            IconButton(
              tooltip: '次のページ',
              onPressed: !_loading ? () => _turnPage(1) : null,
              icon: const Icon(Icons.chevron_right_rounded, color: AppColors.raspberry),
            ),
          ],
          IconButton(
            tooltip: '更新',
            onPressed: _loading ? null : _load,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.raspberry),
                  )
                : const Icon(Icons.refresh_rounded, color: AppColors.raspberry),
          ),
        ],
      ),
    );
  }

  Widget _content() {
    if (_error != null) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: glassCard(opacity: 0.92),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.ink, height: 1.6),
              ),
              if (_needsLogin && widget.onGoLogin != null) ...[
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: AppColors.raspberry),
                  onPressed: widget.onGoLogin,
                  child: const Text('ログイン画面へ'),
                ),
              ],
            ],
          ),
        ),
      );
    }
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator(color: AppColors.raspberry));
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        for (final s in widget.sections) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 4, 6),
            child: Text(
              s.label,
              style: const TextStyle(color: AppColors.raspberry, fontSize: 13, fontWeight: FontWeight.bold),
            ),
          ),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            decoration: glassCard(radius: 18, opacity: 0.93),
            child: CharacterTextView(text: _results[s.path]?.text ?? ''),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GardenPage(
      header: PageHeader(title: widget.title, icon: widget.icon, onMenu: widget.onOpenMenu),
      body: Column(
        children: [
          _toolbar(),
          const SizedBox(height: 8),
          Expanded(child: _content()),
        ],
      ),
    );
  }
}
