import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/character.dart';
import '../models/character_slots.dart';
import '../navigation/app_section.dart';
import '../services/beta_test_switch.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import '../widgets/adventure/area_parts.dart';
import '../widgets/garden_popup.dart';
import '../widgets/battle/battle_controls.dart';
import '../widgets/character/character_icon.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/character/character_text_view.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';
import '../widgets/wallpaper_label.dart';

/// 表示する見出しと、読み込む API の経路の組。
class CharacterSection {
  const CharacterSection(this.label, this.path);

  final String label;
  final String path;
}

/// 文章の要素を押したときの窓に渡す、今の状態と設定の送り口。
class CharacterActions {
  const CharacterActions({
    required this.busy,
    required this.page,
    required this.texts,
    required this.send,
    this.sendAll,
    this.reload,
    this.onCurrentPage = true,
  });

  /// 設定を送っている・読んでいるあいだ。操作は押せなくする。
  final bool busy;

  /// 今表示しているページ（所有品・装備）。
  final int page;

  /// 表示しているページが、キャラクターが今使っているページか。
  /// 今のページにだけ働く操作（装備の着脱）は、ほかのページを見ているあいだは働かない。
  final bool onCurrentPage;

  /// 見出しの経路ごとに読んだ文章（例：/api/character/equipment）。
  final Map<String, CharacterText> texts;

  /// 設定（?set eqp など）を送る。送ったあとに読み直す。
  final Future<void> Function(String command) send;

  /// 設定をいくつか続けて送り、送り終えてから読み直す（例：設定クラスを外して、別のクラスを付ける）。
  /// 無いときは [send] を順に呼ぶ。
  final Future<void> Function(List<String> commands)? sendAll;

  /// 読み直す（サーバーの操作のあとに、新しい表示にする）。
  final Future<void> Function()? reload;

  Future<void> sendEach(List<String> commands) async {
    final all = sendAll;
    if (all != null) return all(commands);
    for (final command in commands) {
      await send(command);
    }
  }
}

/// 画面ごとの、文章の要素を押したときの操作（その要素だけを変える窓を開く）。
abstract class CharacterEditor {
  const CharacterEditor();

  /// 押せる要素か（押せる要素は札の形で出す）。
  bool canTap(CharacterTap tap);

  /// 要素を押したとき。読み書きの最中は呼ばない。
  void open(BuildContext context, CharacterActions actions, CharacterTap tap);
}

/// キャラクターの表示画面（ステータス・所有品・装備）。チャットは使わず、API の文章を表示する。
/// ログインもこの画面の中で行う（未ログインなら入力を出し、名前を押すとキャラクターを切り替えられる）。
/// ページのある画面（所有品・装備）は、上でページをめくって見て、下の「このページに切り替え」で今のページにする。
/// 変えられる要素（装備の欄・所有品のアイテムなど）は、押すとその要素だけを変える窓が開く。
class CharacterTextPage extends StatefulWidget {
  const CharacterTextPage({
    super.key,
    required this.session,
    required this.title,
    required this.icon,
    required this.sections,
    this.active = false,
    this.onOpenMenu,
    this.pageCommand,
    this.editor,
    this.showIcon = false,
    this.onLearnSkills,
    this.showBetaSwitch = false,
    this.subHeader,
  });

  final AppSession session;
  final String title;
  final IconData icon;
  final List<CharacterSection> sections;

  /// 今この画面が表示されているか。表示になったとき読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;

  /// 今のページを切り替えるコマンドの頭（?set stgpage・?set eqppage）。あるときは、ページのある画面。
  final String? pageCommand;

  /// 文章の要素を押したときの操作（例：装備の欄の付け替え・アイテムの数の増減・設定クラスの付け外し）。
  final CharacterEditor? editor;

  /// 上に顔アイコンの欄（見て、変えられる）を出すか（ステータスの画面）。
  final bool showIcon;

  /// 「スキル習得」の画面を開く。あれば、一番下に入口を出す（ステータスの画面）。
  final VoidCallback? onLearnSkills;

  /// 上にβテストスイッチ（ステータス・所有品などを自由に編集できるか）を出すか（ステータスの画面）。
  final bool showBetaSwitch;

  /// 見出しのすぐ下に置く部品（ステータスの仲間の画面の切り替えなど）。
  final Widget? subHeader;

  @override
  State<CharacterTextPage> createState() => _CharacterTextPageState();
}

class _CharacterTextPageState extends State<CharacterTextPage> {
  static const _maxPage = 999;

  bool _loading = false;
  bool _loaded = false;
  String? _error;

  /// 未ログインのときは true（ログインの入力を出す）。
  bool _needsLogin = false;

  /// めくって見ているページ。null のときは、キャラクターが今使っているページ。
  int? _viewPage;

  /// 見出しの経路ごとに読んだ結果。
  Map<String, CharacterText> _results = {};

  /// 設定を送っている間は、続けて送らない。
  bool _sending = false;

  bool get _paged => widget.pageCommand != null;

  @override
  void initState() {
    super.initState();
    // βテストスイッチを切り換えたら、押せる欄が変わるので描き直す
    BetaTestSwitch.enabled.addListener(_onBetaSwitch);
    if (widget.active) _load();
  }

  @override
  void dispose() {
    BetaTestSwitch.enabled.removeListener(_onBetaSwitch);
    super.dispose();
  }

  void _onBetaSwitch() {
    if (mounted) setState(() {});
  }

  @override
  void didUpdateWidget(covariant CharacterTextPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // IndexedStack で先に作られているため、表示に切り替わったときに読み直す（ほかの画面でのログインの反映）。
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
      final entries = await Future.wait(
        widget.sections.map((s) async {
          final text = await widget.session.character.text(
            path: s.path,
            me: widget.session.userId,
            page: _paged ? _viewPage : null,
          );
          return MapEntry(s.path, text);
        }),
      );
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

  /// 設定（?set eqppage など）を送る。Bot は処理し終えてから返事をするので、返事のあとすぐ読み直せば結果が見える。
  Future<void> _sendCommand(String text) => _sendCommands([text]);

  /// 設定をいくつか順に送り、送り終えてから読み直す。
  Future<void> _sendCommands(List<String> texts) async {
    if (_sending || texts.isEmpty) return;
    setState(() => _sending = true);
    try {
      for (final text in texts) {
        await widget.session.character.command(
          message: text,
          appUserId: widget.session.userId,
        );
      }
      if (!mounted) return;
      // 下の操作を覆わないよう、成功の案内は短く出す。
      _showSnack(
        '設定を送りました（結果はチャットにも出ます）',
        duration: const Duration(seconds: 2),
      );
    } on ApiException catch (e) {
      _showSnack(e.message);
      return;
    } catch (e) {
      debugPrint('character command error: $e');
      _showSnack('送信できませんでした');
      return;
    } finally {
      if (mounted) setState(() => _sending = false);
    }
    if (!mounted) return;
    await _load();
  }

  /// 見るページを変える（今のページは変えない）。
  void _viewPageAt(int page) {
    if (_loading || page == _shownPage || page < 1 || page > _maxPage) return;
    setState(() => _viewPage = page);
    _load();
  }

  /// 「ページ N」：1〜9 の番号から選ぶ窓を開き、選んだページを見る。
  Future<void> _choosePage() async {
    final page = await showModalBottomSheet<int>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _PageChooser(
        current: _shownPage,
        onPick: (page) => Navigator.of(sheetContext).pop(page),
      ),
    );
    if (page != null) _viewPageAt(page);
  }

  /// 名前を押したとき：キャラクターを切り替える窓を開く。
  Future<void> _openLogin() async {
    final name = await openLoginSheet(
      context,
      widget.session,
      currentName: _name,
    );
    if (name != null) _onLoggedIn(name);
  }

  /// ログインできたら、そのキャラクターの今のページから読み直す。ログアウトしたら（空）、ログインの欄に戻る。
  void _onLoggedIn(String name) {
    if (!mounted) return;
    setState(() => _viewPage = null);
    _showSnack(
      name.isEmpty ? 'ログアウトしました。' : '「$name」でログインしました。',
      duration: const Duration(seconds: 2),
    );
    _load();
  }

  void _showSnack(
    String text, {
    Duration duration = const Duration(seconds: 4),
  }) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(text), duration: duration));
  }

  String get _name =>
      _needsLogin || _results.isEmpty ? '' : _results.values.first.name;

  /// 今表示しているページ番号。めくったページがあればそれ、無ければ Bot が答えたページ、それも無ければ 1。
  int get _shownPage {
    if (_viewPage != null) return _viewPage!;
    for (final text in _results.values) {
      final page = text.page;
      if (page != null) return page;
    }
    return 1;
  }

  /// キャラクターが今使っているページ（Bot が答えないときは null）。
  int? get _currentPage {
    for (final text in _results.values) {
      if (text.currentPage != null) return text.currentPage;
    }
    return null;
  }

  /// 表示しているページが、今使っているページか。Bot が今のページを答えないときは、めくっていなければ今のページ。
  bool get _onCurrentPage {
    final current = _currentPage;
    return current == null ? _viewPage == null : current == _shownPage;
  }

  Widget _toolbar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 4, 4),
      decoration: glassCard(radius: 18, opacity: 0.94),
      child: Row(
        children: [
          // 名前を押すと、キャラクターを切り替える（ログインする）窓を開く。
          Expanded(
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: _openLogin,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.person_rounded,
                        size: 18,
                        color: AppColors.raspberry.withValues(alpha: 0.8),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          // 読めるまでは空けておく（ログイン中なのに「ログイン」と出さない）
                          _name.isNotEmpty
                              ? _name
                              : _needsLogin
                              ? 'ログイン'
                              : '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: AppColors.ink,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.swap_horiz_rounded,
                        size: 16,
                        color: AppColors.raspberry.withValues(alpha: 0.7),
                        semanticLabel: 'キャラクターを切り替え',
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_paged && _loaded && !_needsLogin) ...[
            IconButton(
              tooltip: '前のページ',
              onPressed: _shownPage > 1 && !_busy
                  ? () => _viewPageAt(_shownPage - 1)
                  : null,
              icon: Icon(
                Icons.chevron_left_rounded,
                color: AppColors.raspberry,
              ),
            ),
            TextButton(
              onPressed: _busy ? null : _choosePage,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.ink,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(0, 36),
              ),
              child: Text(
                'ページ $_shownPage',
                style: const TextStyle(fontSize: 13),
              ),
            ),
            IconButton(
              tooltip: '次のページ',
              onPressed: !_busy && _shownPage < _maxPage
                  ? () => _viewPageAt(_shownPage + 1)
                  : null,
              icon: Icon(
                Icons.chevron_right_rounded,
                color: AppColors.raspberry,
              ),
            ),
          ],
          IconButton(
            tooltip: '更新',
            onPressed: _loading ? null : _load,
            icon: _loading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.raspberry,
                    ),
                  )
                : Icon(Icons.refresh_rounded, color: AppColors.raspberry),
          ),
        ],
      ),
    );
  }

  /// 今、設定を送っているか読んでいるか。そのあいだは操作を押せなくする。
  bool get _busy => _sending || _loading;

  CharacterActions _actions() => CharacterActions(
    busy: _busy || !_loaded || _needsLogin,
    page: _shownPage,
    onCurrentPage: _onCurrentPage,
    texts: _results,
    send: _sendCommand,
    sendAll: _sendCommands,
    reload: _load,
  );

  /// 「このページに切り替え」：見ているページを、キャラクターが今使うページにする。
  /// もう今のページなら、押せない「今のページ」を出す。
  Widget _switchButton() {
    final ready = _loaded && !_needsLogin;
    // 読んでいるあいだも「今のページ」にして、読めたときに文字が入れ替わらないようにする
    if (!ready || _onCurrentPage) {
      return const BattlePillButton(
        label: '今のページ',
        style: 'secondary',
        onTap: null,
      );
    }
    return BattlePillButton(
      label: 'このページに切り替え',
      style: 'secondary',
      onTap: _busy
          ? null
          : () => _sendCommand('${widget.pageCommand} $_shownPage'),
    );
  }

  /// 下の操作。ページのある画面（所有品・装備）だけ、「このページに切り替え」を出す。
  List<Widget> _footer() =>
      _paged ? [const SizedBox(height: 8), _switchButton()] : const [];

  /// 文章の要素を押したとき。読み書きの最中は何もしない。
  void _onTap(CharacterTap tap) {
    final actions = _actions();
    if (actions.busy) return;
    widget.editor?.open(context, actions, tap);
  }

  /// 見出しの右に出す、アプリだけの情報（チャットの ?show eqp には無い）。
  /// 上にまとめず、変えるときに見る場所（防御点は「装備」、装備スキルの数は「装備スキル」、枠は「所持品」）に付ける。
  Map<String, Widget> _besideHeadings(CharacterText? result) => {
    if (result?.defense case final defense?)
      '装備': DefenseBadge(defense: defense),
    if (result case CharacterText(:final text, skillLimit: final limit?))
      '装備スキル': SkillLimitBadge(count: equippedSkillCount(text), limit: limit),
    if (result?.carry case final carry?) '所持品': CarryUsageBadge(carry: carry),
  };

  Widget _content() {
    if (_needsLogin) {
      return CharacterLoginCard(
        session: widget.session,
        onLoggedIn: _onLoggedIn,
      );
    }
    if (_error != null) {
      return Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: descriptionCard(),
          child: Text(
            _error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.ink, height: 1.6),
          ),
        ),
      );
    }
    if (!_loaded) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.raspberry),
      );
    }
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        if (widget.showIcon)
          CharacterIconCard(
            // キャラクターが変わったら読み直す
            key: ValueKey(_results.values.firstOrNull?.name ?? ''),
            session: widget.session,
          ),
        if (widget.showBetaSwitch) const BetaTestSwitchCard(),
        for (final s in widget.sections) ...[
          // 上の切り替えと同じ名前なので、区画が1つなら名前は出さない
          if (widget.sections.length > 1) _SectionLabel(s.label),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: AreaCard.gap),
            padding: const EdgeInsets.fromLTRB(
              16 - CharacterTextView.inset,
              10,
              16,
              16,
            ),
            decoration: descriptionCard(radius: 24),
            child: (_results[s.path]?.text ?? '').isEmpty && _paged
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(
                      CharacterTextView.inset,
                      6,
                      0,
                      0,
                    ),
                    child: Text(
                      'このページには、まだ何もありません。',
                      style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
                    ),
                  )
                : CharacterTextView(
                    text: _results[s.path]?.text ?? '',
                    canTap: widget.editor?.canTap,
                    onTap: widget.editor == null ? null : _onTap,
                    beside: _besideHeadings(_results[s.path]),
                  ),
          ),
        ],
        if (widget.onLearnSkills case final open?) _SkillLearningEntry(open),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return GardenPage(
      header: withSubHeader(
        PageHeader(
          title: widget.title,
          icon: widget.icon,
          onMenu: widget.onOpenMenu,
        ),
        widget.subHeader,
      ),
      body: Column(
        children: [
          _toolbar(),
          const SizedBox(height: 8),
          Expanded(child: _content()),
        ],
      ),
      footer: _footer(),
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
    return GardenPopup(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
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

/// 装備の文章の見出しの右に出す札。防御点・装備スキル・所持品の枠を、同じ見た目にする。
class _HeadingBadge extends StatelessWidget {
  const _HeadingBadge({
    required this.icon,
    required this.text,
    required this.label,
    this.over = false,
  });

  final IconData icon;
  final InlineSpan text;

  /// 読み上げる文。
  final String label;

  /// 上限を超えているか（赤くする）。
  final bool over;

  @override
  Widget build(BuildContext context) {
    final color = over ? AppColors.danger : AppColors.raspberry;
    return Semantics(
      label: label,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: color.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
            Text.rich(
              text,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 「装備スキル」の見出しの右に出す、装備スキルの数と装備できる数（上限を超えていれば赤）。
class SkillLimitBadge extends StatelessWidget {
  const SkillLimitBadge({super.key, required this.count, required this.limit});

  final int count;
  final int limit;

  @override
  Widget build(BuildContext context) => _HeadingBadge(
    icon: Icons.auto_awesome_outlined,
    text: TextSpan(text: '$count/$limit'),
    label: '装備スキル $count個 上限$limit個',
    over: count > limit,
  );
}

/// 「装備」の見出しの右に出す防御点。
class DefenseBadge extends StatelessWidget {
  const DefenseBadge({super.key, required this.defense});

  final double defense;

  @override
  Widget build(BuildContext context) => _HeadingBadge(
    icon: Icons.shield_outlined,
    text: TextSpan(text: '防御点 ${formatNumber(defense)}'),
    label: '防御点 ${formatNumber(defense)}',
  );
}

/// 「所持品」の見出しの右に出す、所持品の枠の使い方（サイズごとの「持っている数/持てる数」）。
/// 持てる数を超えていれば赤くし、超えていないサイズは薄くして、どれが超えているか分かるようにする。
class CarryUsageBadge extends StatelessWidget {
  const CarryUsageBadge({super.key, required this.carry});

  final CarryUsage carry;

  @override
  Widget build(BuildContext context) {
    final over = carry.slots.any((s) => s.over);
    final calm = over ? TextStyle(color: AppColors.inkSoft) : null;
    return _HeadingBadge(
      icon: Icons.backpack_outlined,
      over: over,
      label: [
        '所持品の枠',
        for (final s in carry.slots) 'サイズ${s.size} ${s.used}個 上限${s.limit}個',
        if (carry.unknown > 0) 'サイズ不明 ${carry.unknown}個',
      ].join('、'),
      text: TextSpan(
        children: [
          for (final (i, s) in carry.slots.indexed)
            TextSpan(
              text: '${i > 0 ? '  ' : ''}${s.size} ${s.used}/${s.limit}',
              style: s.over ? null : calm,
            ),
          if (carry.unknown > 0)
            TextSpan(text: '  不明 ${carry.unknown}', style: calm),
        ],
      ),
    );
  }
}

/// カードの上に置く、区画の名前。
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: WallpaperLabel(
      text,
      style: TextStyle(
        color: AppColors.raspberry,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
}

/// ステータスの一番下に置く、スキル習得の画面への入口。
class _SkillLearningEntry extends StatelessWidget {
  const _SkillLearningEntry(this.onTap);

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          icon: AppSection.skillLearning.icon,
          title: AppSection.skillLearning.label,
        ),
        const SizedBox(height: 8),
        Text(
          '決意を消費して、新しいスキルやクラスを習得します。',
          style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
        ),
        const SizedBox(height: 10),
        BattlePillButton(
          label: '習得するスキル・クラスを選ぶ',
          style: 'primary',
          onTap: onTap,
        ),
      ],
    ),
  );
}

/// βテストスイッチの欄。ON のあいだは、ステータス・所有品・装備の画面の値を今までどおり自由に編集できる。
/// OFF にすると、宣言の処理が記録する値（ステータスの基本・成長・習得の一覧、所有品の追加・増加）は手で変えない。
class BetaTestSwitchCard extends StatelessWidget {
  const BetaTestSwitchCard({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: BetaTestSwitch.enabled,
    builder: (context, on, _) => Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: AreaCard.gap),
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 10),
      decoration: descriptionCard(radius: 24),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'βテストスイッチ',
                  style: TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  on
                      ? 'ON：ステータス・所有品・装備を自由に編集できます。'
                      : 'OFF：基本・成長・習得の一覧と、所有品の追加・増加は編集できません（所有品の削除・ページの切り替えはできます）。',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                ),
              ],
            ),
          ),
          Switch(
            value: on,
            onChanged: BetaTestSwitch.set,
            activeThumbColor: AppColors.raspberry,
          ),
        ],
      ),
    ),
  );
}
