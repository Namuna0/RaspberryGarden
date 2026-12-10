import 'package:flutter/material.dart';
import '../config/app_config.dart';
import '../routes/character_api.dart';
import '../routes/white_fade.dart';
import '../services/app_user_service.dart';
import '../theme/app_theme.dart';
import '../widgets/character_text_view.dart';
import '../widgets/page_header.dart';

/// 読み込む表示（見出しと API の経路）。
class CharacterSection {
  const CharacterSection(this.label, this.path);

  final String label;
  final String path;
}

/// キャラクターの表示画面（ステータス・装備・所有品）。チャットは使わず、API の文章を表示する。
class CharacterTextPage extends StatefulWidget {
  const CharacterTextPage({
    super.key,
    required this.title,
    required this.icon,
    required this.sections,
    this.pageable = false,
    this.active = false,
    this.onOpenMenu,
    this.onGoLogin,
  });

  final String title;
  final IconData icon;
  final List<CharacterSection> sections;

  /// 所有品のように、ページを切り替えられるか。
  final bool pageable;

  /// 今この画面が表示されているか。表示になったとき読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;
  final VoidCallback? onGoLogin;

  @override
  State<CharacterTextPage> createState() => _CharacterTextPageState();
}

class _CharacterTextPageState extends State<CharacterTextPage> with SingleTickerProviderStateMixin {
  late final AnimationController _fade;
  String? _appUserId;
  bool _loading = false;
  bool _loaded = false;
  String? _error;
  String _name = '';
  int? _page;
  final Map<String, String> _texts = {};

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await _fade.reverse().timeout(const Duration(milliseconds: 500), onTimeout: () {});
      _appUserId = await AppUserService.getOrCreateAppUserId();
      if (widget.active) await _load();
    });
  }

  @override
  void didUpdateWidget(covariant CharacterTextPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // IndexedStack で先に作られているため、表示に切り替わったときに読み直す（ログイン後の反映）。
    if (widget.active && !oldWidget.active) _load();
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final me = _appUserId;
    if (me == null || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final texts = <String, String>{};
      var name = '';
      for (final s in widget.sections) {
        final r = await fetchCharacterText(
          baseUrl: AppConfig.baseUrl,
          apiKey: AppConfig.apiKey,
          appUserId: me,
          path: s.path,
          page: widget.pageable ? _page : null,
        );
        texts[s.path] = r.text;
        name = r.name;
      }
      if (!mounted) return;
      setState(() {
        _texts
          ..clear()
          ..addAll(texts);
        _name = name;
        _loaded = true;
      });
    } on CharacterApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('character load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 所有品の「✥ページN」からページ番号を読む。
  int get _shownPage {
    final m = RegExp(r'✥ページ(\d+)').firstMatch(_texts.values.join('\n'));
    return _page ?? (m == null ? 1 : int.parse(m.group(1)!));
  }

  void _turnPage(int delta) {
    final next = (_shownPage + delta).clamp(1, 999).toInt();
    setState(() => _page = next);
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

  Widget _body() {
    if (_error != null) {
      final needsLogin = _error!.contains('ログイン');
      return Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: glassCard(opacity: 0.92),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.ink, height: 1.6)),
              if (needsLogin && widget.onGoLogin != null) ...[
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
            child: Text(s.label, style: const TextStyle(color: AppColors.raspberry, fontSize: 13, fontWeight: FontWeight.bold)),
          ),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            decoration: glassCard(radius: 18, opacity: 0.93),
            child: CharacterTextView(text: _texts[s.path] ?? ''),
          ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      backgroundColor: Colors.transparent,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset('assets/images/main.png', fit: BoxFit.cover),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  PageHeader(title: widget.title, icon: widget.icon, onMenu: widget.onOpenMenu),
                  const SizedBox(height: 8),
                  _toolbar(),
                  const SizedBox(height: 8),
                  Expanded(child: _body()),
                ],
              ),
            ),
          ),
          WhiteFadeOverlay(animation: _fade, curve: Curves.easeOut),
        ],
      ),
    );
  }
}
