import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/character.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/battle/battle_controls.dart';
import '../widgets/character/character_text_view.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 表示する見出しと、読み込む API の経路の組。
class CharacterSection {
  const CharacterSection(this.label, this.path);

  final String label;
  final String path;
}

/// 下の操作（画面の footer）に渡す、今の状態と設定の送り口。
class CharacterActions {
  const CharacterActions({
    required this.busy,
    required this.page,
    required this.texts,
    required this.send,
  });

  /// 設定を送っている・読んでいるあいだ。操作は押せなくする。
  final bool busy;

  /// 今表示しているページ（所有品・装備）。
  final int page;

  /// 見出しの経路ごとに読んだ文章（例：/api/character/equipment）。
  final Map<String, CharacterText> texts;

  /// 設定（?add sta など）を送る。送ったあとに読み直す。
  final Future<void> Function(String command) send;
}

/// キャラクターの表示画面（ステータス・装備・所有品）。チャットは使わず、API の文章を表示する。
/// 入力欄は出さず、関連する操作はボタンで送る（例：装備のページを前後へ送る）。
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
    this.pageCommand,
    this.footerBuilder,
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

  /// ページを切り替えるコマンドの頭（例：?set eqppage）。あるときは、前後のページと選ぶ操作を下に出す。
  final String? pageCommand;

  /// 画面ごとの操作（例：称号の追加・アイテムの更新・装備の着脱）。ページの前後の操作より上に出す。
  final List<Widget> Function(BuildContext context, CharacterActions actions)? footerBuilder;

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

  /// 利用者が選んだページ（所有品・装備）。null のときは Bot が覚えている今のページ。
  /// 設定を送っている間は、送ったページを出す（読み直すまでの間）。
  int? _requestedPage;

  /// 見出しの経路ごとに読んだ結果。
  Map<String, CharacterText> _results = {};

  /// 設定を送っている間は、続けて送らない。
  bool _sending = false;

  /// 設定を送った回数。続けて送ったとき、前の分の読み直しが、あとで選んだページの表示を戻さないようにする。
  int _commandCount = 0;

  /// 設定を送ってから、Bot が書き終わるころに読み直す（すぐと、少し後の2回）。
  static const _reloadDelay = Duration(milliseconds: 600);
  static const _settleDelay = Duration(milliseconds: 1500);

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

  /// 設定（?set eqppage など）を送る。結果の案内はチャットに出るので、画面は送った後に読み直す。
  Future<void> _sendCommand(String text) async {
    if (_sending) return;
    final count = ++_commandCount;
    setState(() => _sending = true);
    try {
      await widget.session.character.command(
        message: text,
        appUserId: widget.session.userId,
      );
      if (!mounted) return;
      // 下の操作を覆わないよう、成功の案内は短く出す。
      _showSnack('設定を送りました（結果はチャットにも出ます）', duration: const Duration(seconds: 2));
    } on ApiException catch (e) {
      _showBotPage(count);
      _showSnack(e.message);
      return;
    } catch (e) {
      debugPrint('character command error: $e');
      _showBotPage(count);
      _showSnack('送信できませんでした');
      return;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    await Future<void>.delayed(_reloadDelay);
    if (!mounted) return;
    await _load();
    await Future<void>.delayed(_settleDelay);
    if (!mounted) return;
    await _load();
    // 読み直したあとは、Bot が書いた今のページを出す。
    _showBotPage(count);
  }

  /// 選んだ番号を外して、Bot が覚えている今のページを出す（送れなかったときと、読み直したあと）。
  /// 画面が閉じられていたら何もしない。あとから別の設定を送っていたら、そちらが選んだ番号を残す。
  /// 所有品のように、見るページを自分でめくる画面では、めくったページのままにする（更新しても同じページを読む）。
  void _showBotPage(int count) {
    if (!mounted || widget.pageable || count != _commandCount) return;
    setState(() => _requestedPage = null);
  }

  /// ページを選んだ番号に変えて、設定を送る。
  void _changeTo(int page) {
    if (_sending || page == _shownPage || page < 1 || page > _maxPage) return;
    setState(() => _requestedPage = page);
    _sendCommand('${widget.pageCommand} $page');
  }

  void _changePage(int delta) => _changeTo(_shownPage + delta);

  /// 「ページ N」：1〜9 の番号から選ぶ窓を開き、選んだページに変える。
  Future<void> _choosePage() async {
    final page = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _PageChooser(
        current: _shownPage,
        onPick: (page) => Navigator.of(sheetContext).pop(page),
      ),
    );
    if (page != null) _changeTo(page);
  }

  void _showSnack(String text, {Duration duration = const Duration(seconds: 4)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text), duration: duration),
    );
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

  /// 今、設定を送っているか読んでいるか。そのあいだは操作を押せなくする。
  bool get _busy => _sending || _loading;

  CharacterActions _actions() => CharacterActions(
        busy: _busy,
        page: _shownPage,
        texts: _results,
        send: _sendCommand,
      );

  /// 下の操作（ページを切り替える画面）：前のページ・今のページ（押すと選ぶ）・次のページ。
  /// 1ページ目の前のページは押せない。読み書きの最中は、すべて押せない。
  Widget _pageRow() {
    return Row(
      children: [
        Expanded(
          child: BattlePillButton(
            label: '前のページ',
            style: 'secondary',
            onTap: _busy || _shownPage <= 1 ? null : () => _changePage(-1),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: BattlePillButton(
            label: 'ページ $_shownPage',
            style: 'primary',
            onTap: _busy ? null : _choosePage,
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: BattlePillButton(
            label: '次のページ',
            style: 'secondary',
            onTap: _busy ? null : () => _changePage(1),
          ),
        ),
      ],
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
      footer: [
        if (widget.footerBuilder != null || widget.pageCommand != null) const SizedBox(height: 8),
        if (widget.footerBuilder != null) ...widget.footerBuilder!(context, _actions()),
        if (widget.footerBuilder != null && widget.pageCommand != null) const SizedBox(height: 8),
        if (widget.pageCommand != null) _pageRow(),
      ],
    );
  }
}

/// ページの番号（1〜9）を並べて選ぶ窓。今のページは濃く出す。
class _PageChooser extends StatelessWidget {
  const _PageChooser({required this.current, required this.onPick});

  final int current;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: glassCard(radius: 24, opacity: 0.97),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'ページを選ぶ',
            style: TextStyle(color: AppColors.ink, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var n = 1; n <= 9; n++)
                SizedBox(
                  width: 100,
                  child: BattlePillButton(
                    label: '$n',
                    style: n == current ? 'primary' : 'secondary',
                    onTap: () => onPick(n),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
