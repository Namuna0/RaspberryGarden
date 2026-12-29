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

/// 「スキル習得」（キャラクター記録のステータスから開く）。決意を消費して、ログイン中のキャラクターがスキルを習得する。
/// 分類の札を押すと、その下にスキルが並ぶ。スキルを押すと、説明を見て習得する窓が開く。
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

  /// 習得を送っているスキル（送っているあいだは、ほかも押せない）。
  String? _learning;

  /// 今すぐ習得できるものだけを出すか。
  bool _onlyReady = false;

  /// 開いている分類。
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
  Future<void> _openSkill(SkillLearning all, LearnableSkill skill) async {
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SkillLearnSheet(
        all: all,
        skill: skill,
        load: widget.session.database.text,
        enabled: _learning == null,
      ),
    );
    if (ok != true || !mounted || _learning != null) return;
    setState(() => _learning = skill.name);
    CharacterRunResult result;
    try {
      result = await widget.session.character.learnSkill(
        appUserId: widget.session.userId,
        skill: skill.name,
        cost: skill.cost,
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
      title: 'スキルの習得',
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
        Expanded(child: _list(all)),
      ],
    );
  }

  Widget _list(SkillLearning all) {
    final query = _search.text.trim();
    final shown = [
      for (final s in all.skills)
        if ((!_onlyReady || all.canLearn(s)) &&
            (query.isEmpty || s.matches(query)))
          s,
    ];
    if (shown.isEmpty) {
      return ListView(
        padding: EdgeInsets.zero,
        children: [
          InfoCard(
            text: query.isNotEmpty
                ? '「$query」に当てはまるスキルはありません。'
                : _onlyReady
                ? '今習得できるスキルはありません。'
                : '決意で習得できるスキルは、もう残っていません。',
          ),
        ],
      );
    }
    final searching = query.isNotEmpty;
    final groups = all.groups(shown);
    final own = [
      for (final e in groups.entries)
        if (e.value.any((s) => s.byClass)) e.key,
    ];
    final others = [
      for (final name in groups.keys)
        if (!own.contains(name)) name,
    ];
    List<Widget Function()> skills(String name) => [
      for (final (i, s) in groups[name]!.indexed)
        () => LearnableSkillRow(
          skill: s,
          determination: all.determination,
          learning: _learning == s.name,
          first: i == 0,
          last: i == groups[name]!.length - 1,
          onTap: () => _openSkill(all, s),
        ),
      () => const SizedBox(height: 12),
    ];
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: LayoutBuilder(
        builder: (context, box) {
          final columns = (box.maxWidth / 220).floor().clamp(2, 4);
          // 件数が多いので、見えている行だけを組み立てる
          final rows = <Widget Function()>[
            if (searching)
              // 探しているあいだは、分類の札を挟まず、見つかったスキルをそのまま並べる
              for (final name in groups.keys) ...[
                () => _Heading('$name（${groups[name]!.length}）'),
                ...skills(name),
              ]
            else
              for (final (title, names) in [
                ('習得しているクラスのスキル', own),
                (own.isEmpty ? 'スキルの分類' : 'ほかのスキル', others),
              ])
                if (names.isNotEmpty) ...[
                  () => _Heading(title),
                  for (var i = 0; i < names.length; i += columns) ...[
                    () => _tiles(all, groups, names, i, columns),
                    for (final name in names.skip(i).take(columns))
                      if (_open.contains(name)) ...skills(name),
                  ],
                  () => const SizedBox(height: 6),
                ],
          ];
          return ListView.builder(
            padding: const EdgeInsets.only(bottom: 20),
            itemCount: rows.length,
            itemBuilder: (_, i) => rows[i](),
          );
        },
      ),
    );
  }

  /// 分類の札の1段（[start] から [columns] 個）。
  Widget _tiles(
    SkillLearning all,
    Map<String, List<LearnableSkill>> groups,
    List<String> names,
    int start,
    int columns,
  ) {
    final line = names.skip(start).take(columns).toList();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          for (var c = 0; c < columns; c++) ...[
            if (c > 0) const SizedBox(width: 8),
            Expanded(
              child: c < line.length
                  ? SkillGroupTile(
                      name: line[c],
                      ready: groups[line[c]]!.where(all.canLearn).length,
                      count: groups[line[c]]!.length,
                      open: _open.contains(line[c]),
                      // 同じ段では1つだけ開く（どの札の中身か、すぐ上を見れば分かるように）
                      onTap: () => setState(() {
                        final open = _open.contains(line[c]);
                        _open.removeAll(line);
                        if (!open) _open.add(line[c]);
                      }),
                    )
                  : const SizedBox(),
            ),
          ],
        ],
      ),
    );
  }
}

/// 一覧の区切りの見出し。
class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
    child: Text(
      text,
      style: TextStyle(
        color: AppColors.raspberry,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      ),
    ),
  );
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
                label: 'すべて ${all.skills.length}',
                style: onlyReady ? 'secondary' : 'primary',
                compact: true,
                onTap: () => onOnlyReady(false),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: BattlePillButton(
                label: '今習得できる ${all.skills.where(all.canLearn).length}',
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
