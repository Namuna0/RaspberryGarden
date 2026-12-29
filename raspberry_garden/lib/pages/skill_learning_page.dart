import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/character_growth.dart';
import '../models/skill_learning.dart';
import '../navigation/app_section.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/battle/battle_controls.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/character/sheet_parts.dart';
import '../widgets/character/skill_learning_parts.dart';
import '../widgets/garden_page.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';

/// 「スキル習得」（キャラクター記録のステータスから開く）。決意を消費して、ログイン中のキャラクターがスキルかクラスを習得する。
/// 大分類の札（一般・戦士・射手・魔術師・支援…）で切り替え、クラスはランクの順に縦に並べる。
/// クラスを押すと、その下にクラスの習得とそのスキルが並び、それを押すと、説明を見て習得する窓が開く。
/// 習得条件を満たしているか・消費する決意はサーバーが決め、習得もサーバーが既存の ?add sta と ?det で記録する。
class SkillLearningPage extends StatefulWidget {
  const SkillLearningPage({
    super.key,
    required this.session,
    this.active = true,
    this.onOpenMenu,
    this.onBack,
  });

  final AppSession session;

  /// 表示されているか。表示に切り替わったときに読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;

  /// キャラクター記録のステータスへ戻る。無ければ、戻るボタンを出さない。
  final VoidCallback? onBack;

  @override
  State<SkillLearningPage> createState() => _SkillLearningPageState();
}

class _SkillLearningPageState extends State<SkillLearningPage> {
  final _search = TextEditingController();
  SkillLearning? _all;
  String? _error;
  bool _needsLogin = false;
  bool _loading = false;

  /// 習得を送っているもの（送っているあいだは、ほかも押せない）。
  LearnEntry? _learning;

  /// 今すぐ習得できるものだけを出すか。
  bool _onlyReady = false;

  /// 選んでいる大分類（まだ選んでいなければ null で、最初のもの）。
  String? _kind;

  String _kindOf(SkillLearning all) =>
      all.kinds.contains(_kind) ? _kind! : all.kinds.firstOrNull ?? '';

  /// 開いているクラス（LearnSection.key）。
  final _open = <String>{};

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant SkillLearningPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await widget.session.character.learnableSkills(
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() {
        _all = all;
        _needsLogin = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _needsLogin = e.statusCode == 409;
        _error = e.message;
      });
    } catch (e) {
      debugPrint('skill learning load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 説明と、決意がどうなるかを窓で見せてから習得する。結果は必ず窓で見せてから、一覧を読み直す。
  Future<void> _openEntry(SkillLearning all, LearnEntry entry) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SkillLearnSheet(
        all: all,
        entry: entry,
        // 同じ名前のスキルとクラスがあるので、種類を決めて読む
        load: (name) => widget.session.database.text(
          name,
          kind: entry.isClass ? 'class' : 'skill',
        ),
        enabled: _learning == null,
      ),
    );
    if (ok != true || !mounted || _learning != null) return;
    setState(() => _learning = entry);
    CharacterRunResult result;
    try {
      result = await widget.session.character.learn(
        appUserId: widget.session.userId,
        entry: entry,
      );
    } on ApiException catch (e) {
      result = CharacterRunResult(ok: false, message: e.message);
    } catch (e) {
      debugPrint('skill learning error: $e');
      result = const CharacterRunResult(
        ok: false,
        message: '送信できませんでした。習得できたかは、一覧を読み直して確かめてください。',
      );
    }
    if (!mounted) return;
    setState(() => _learning = null);
    await showRunResult(
      context,
      title: entry.isClass ? 'クラスの習得' : 'スキルの習得',
      ok: result.ok,
      message: result.message,
      record: result.record,
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => GardenPage(
    header: PageHeader(
      title: AppSection.skillLearning.label,
      icon: AppSection.skillLearning.icon,
      onMenu: widget.onOpenMenu,
      onBack: widget.onBack,
      backLabel: '${AppSection.status.tabLabel}へ戻る',
    ),
    body: _body(),
  );

  Widget _body() {
    if (_needsLogin) {
      return CharacterLoginCard(
        session: widget.session,
        onLoggedIn: (_) => _load(),
      );
    }
    if (_error case final error?) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InfoCard(text: error),
            TextButton.icon(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('読み直す'),
            ),
          ],
        ),
      );
    }
    final all = _all;
    if (all == null) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.raspberry),
      );
    }
    // 入力欄は一覧の外に置く（文字を打つたびに一覧が変わっても、入力の相手が変わらない）
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Summary(
          all: all,
          search: _search,
          onlyReady: _onlyReady,
          onOnlyReady: (value) => setState(() => _onlyReady = value),
        ),
        const SizedBox(height: 8),
        if (_search.text.trim().isEmpty) ...[
          LearnKindTabs(
            kinds: all.kinds,
            selected: _kindOf(all),
            has: (kind) =>
                all.unlearned.any((e) => e.kind == kind && _shows(all, e)),
            onSelect: (kind) => setState(() => _kind = kind),
          ),
          const SizedBox(height: 8),
        ],
        Expanded(child: _list(all)),
      ],
    );
  }

  /// 今の絞り込みと検索で出すものか。
  bool _shows(SkillLearning all, LearnEntry e) {
    if (_onlyReady && !all.canLearn(e)) return false;
    final query = _search.text.trim();
    return query.isEmpty || e.matches(query);
  }

  Widget _list(SkillLearning all) {
    final query = _search.text.trim();
    // 絞っていないときは、中身の残っていないクラスも出す
    final narrowed = _onlyReady || query.isNotEmpty;
    final show = narrowed ? (LearnEntry e) => _shows(all, e) : null;
    // 探しているあいだは、大分類をまたいで、見つかったものをそのまま並べる
    final sections = [
      for (final kind in query.isEmpty ? [_kindOf(all)] : all.kinds)
        ...all.sections(kind, show: show),
    ];
    if (sections.isEmpty) {
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          InfoCard(
            text: query.isNotEmpty
                ? '「$query」に当てはまるスキル・クラスはありません。'
                : _onlyReady
                ? '「${_kindOf(all)}」に、今習得できるスキル・クラスはありません。'
                : '習得できるスキル・クラスはありません。',
          ),
        ],
      );
    }
    // 件数が多いので、見えている行だけを組み立てる
    final rows = <Widget Function()>[];
    int? rank;
    for (final s in sections) {
      final entries = [
        if (s.entry case final c? when show?.call(c) ?? true) c,
        ...s.skills,
      ];
      if (query.isNotEmpty) {
        rows.add(
          () => LearnRankHeading(
            [s.kind, if (s.rank > 0) 'ランク${s.rank}', s.name].join('・'),
          ),
        );
      } else {
        if (s.rank != rank) {
          rank = s.rank;
          if (s.rank > 0) rows.add(() => LearnRankHeading('ランク${s.rank}'));
        }
        final open = _open.contains(s.key);
        rows.add(
          () => LearnSectionHeader(
            all: all,
            section: s,
            open: open,
            onTap: () =>
                setState(() => open ? _open.remove(s.key) : _open.add(s.key)),
          ),
        );
        if (!open) {
          rows.add(() => const SizedBox(height: 8));
          continue;
        }
      }
      for (final (i, e) in entries.indexed) {
        rows.add(
          () => LearnEntryRow(
            all: all,
            entry: e,
            learning: _learning == e,
            first: query.isNotEmpty && i == 0,
            last: i == entries.length - 1,
            onTap: () => _openEntry(all, e),
          ),
        );
      }
      rows.add(() => const SizedBox(height: 12));
    }
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: ListView.builder(
        // 大分類を替えたら、一番上から見せる
        key: ValueKey(query.isEmpty ? _kindOf(all) : ''),
        padding: const EdgeInsets.only(bottom: 20),
        itemCount: rows.length,
        itemBuilder: (_, i) => rows[i](),
      ),
    );
  }
}

/// 検索・今の決意・絞り込み。一覧を広く使えるように、2段にまとめる。
class _Summary extends StatelessWidget {
  const _Summary({
    required this.all,
    required this.search,
    required this.onlyReady,
    required this.onOnlyReady,
  });

  final SkillLearning all;
  final TextEditingController search;
  final bool onlyReady;
  final ValueChanged<bool> onOnlyReady;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: descriptionCard(radius: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: _searchField()),
            const SizedBox(width: 12),
            Text(
              '決意 ',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
            ),
            Text(
              '${all.determination}',
              style: TextStyle(
                color: AppColors.raspberry,
                fontSize: 22,
                height: 1.1,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 6),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: BattlePillButton(
                label: 'すべて ${all.unlearned.length}',
                style: onlyReady ? 'secondary' : 'primary',
                compact: true,
                onTap: () => onOnlyReady(false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: BattlePillButton(
                label: '今習得できる ${all.unlearned.where(all.canLearn).length}',
                style: onlyReady ? 'primary' : 'secondary',
                compact: true,
                onTap: () => onOnlyReady(true),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  Widget _searchField() => Material(
    color: Colors.transparent,
    child: TextField(
      controller: search,
      textInputAction: TextInputAction.search,
      style: TextStyle(color: AppColors.ink, fontSize: 14),
      decoration: InputDecoration(
        hintText: '名前・クラスで探す',
        hintStyle: TextStyle(color: AppColors.inkSoft, fontSize: 13),
        isDense: true,
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.8),
        contentPadding: const EdgeInsets.symmetric(vertical: 10),
        prefixIcon: Icon(
          Icons.search_rounded,
          color: AppColors.inkSoft,
          size: 20,
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 38),
        // 「×」が出ても、欄の高さを変えない
        suffixIconConstraints: const BoxConstraints(
          minWidth: 38,
          maxHeight: 38,
        ),
        suffixIcon: search.text.isEmpty
            ? null
            : IconButton(
                tooltip: '検索をやめる',
                padding: EdgeInsets.zero,
                onPressed: search.clear,
                icon: Icon(
                  Icons.close_rounded,
                  color: AppColors.inkSoft,
                  size: 20,
                ),
              ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(20),
          borderSide: BorderSide.none,
        ),
      ),
    ),
  );
}
