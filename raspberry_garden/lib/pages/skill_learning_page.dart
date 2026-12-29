import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/character_growth.dart';
import '../models/skill_learning.dart';
import '../navigation/app_section.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/adventure/area_parts.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/character/sheet_parts.dart';
import '../widgets/creation/creation_parts.dart';
import '../widgets/garden_page.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';
import '../widgets/section_bar.dart';

/// 「スキル習得」（キャラクター記録のステータスから開く）。決意を消費して、ログイン中のキャラクターがスキルを習得する。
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

  /// 開いている見出し。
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

  /// 確かめてから習得する。結果は必ず窓で見せてから、一覧を読み直す。
  Future<void> _learn(SkillLearning all, LearnableSkill skill) async {
    if (_learning != null) return;
    final ok = await confirmAction(
      context,
      title: '《${skill.name}》を習得する',
      body: [
        '${all.name}が習得します。',
        if (skill.cost == 0)
          '決意は消費しません。'
        else
          '決意 ${all.determination} → ${all.determination - skill.cost}（${skill.cost}消費）',
        if (skill.notes.isNotEmpty) '（${skill.notes.join('、')}）',
        if (skill.cost > 0) '\n消費した決意は戻りません。',
      ].join('\n'),
      action: '習得する',
    );
    if (!ok || !mounted) return;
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
    // 件数が多いので、見えている行だけを組み立てる。検索しているあいだは、すべての見出しを開く
    final rows = <Widget Function()>[
      for (final MapEntry(key: name, value: list)
          in all.groups(shown).entries) ...[
        () => SectionBar(
          name: name,
          mark: list.any((s) => s.byClass) ? '習得しているクラスのスキル' : null,
          count: '習得可 ${list.where(all.canLearn).length}/${list.length}',
          open: query.isNotEmpty || _open.contains(name),
          onTap: () => setState(
            () => _open.contains(name) ? _open.remove(name) : _open.add(name),
          ),
        ),
        if (query.isNotEmpty || _open.contains(name))
          for (final s in list)
            () => _SkillCard(
              skill: s,
              determination: all.determination,
              learning: _learning == s.name,
              onLearn: all.canLearn(s) && _learning == null
                  ? () => _learn(all, s)
                  : null,
              onDetail: () => showCreationDetail(
                context,
                s.name,
                widget.session.database.text,
              ),
            ),
      ],
    ];
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 20),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) => rows[i](),
      ),
    );
  }
}

/// 今の決意と、検索・絞り込み。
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
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Text(
                all.name,
                style: TextStyle(
                  color: AppColors.ink,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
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
          ],
        ),
        const SizedBox(height: 8),
        Material(
          color: Colors.transparent,
          child: TextField(
            controller: search,
            textInputAction: TextInputAction.search,
            style: TextStyle(color: AppColors.ink, fontSize: 15),
            decoration: InputDecoration(
              hintText: 'スキル・クラスの名前で探す',
              hintStyle: TextStyle(color: AppColors.inkSoft, fontSize: 14),
              isDense: true,
              filled: true,
              fillColor: Colors.white.withValues(alpha: 0.7),
              contentPadding: const EdgeInsets.symmetric(vertical: 11),
              prefixIcon: Icon(
                Icons.search_rounded,
                color: AppColors.inkSoft,
                size: 20,
              ),
              suffixIcon: search.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: '検索をやめる',
                      onPressed: search.clear,
                      icon: Icon(
                        Icons.close_rounded,
                        color: AppColors.inkSoft,
                        size: 20,
                      ),
                    ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(22),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            ChoiceChip(
              label: const Text('すべて'),
              selected: !onlyReady,
              onSelected: (_) => onOnlyReady(false),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text('今習得できる ${all.skills.where(all.canLearn).length}'),
              selected: onlyReady,
              onSelected: (_) => onOnlyReady(true),
            ),
          ],
        ),
      ],
    ),
  );
}

/// スキル1つ。押すと説明を出し、条件と決意が足りていれば習得のボタンを押せる。
class _SkillCard extends StatelessWidget {
  const _SkillCard({
    required this.skill,
    required this.determination,
    required this.learning,
    required this.onDetail,
    this.onLearn,
  });

  final LearnableSkill skill;
  final int determination;
  final bool learning;
  final VoidCallback onDetail;
  final VoidCallback? onLearn;

  @override
  Widget build(BuildContext context) {
    final s = skill;
    final short = s.cost - determination;
    final changed = s.cost != s.baseCost;
    // 見出しと同じ分類は、もう出ているので繰り返さない
    final categories = [
      for (final c in s.categories)
        if (c != s.group) c,
    ];
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onDetail,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
        decoration: descriptionCard(radius: 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(text: '${s.name} '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: Icon(
                            Icons.info_outline_rounded,
                            size: 15,
                            color: AppColors.inkSoft,
                            semanticLabel: '詳しく見る',
                          ),
                        ),
                      ],
                    ),
                    style: TextStyle(
                      color: AppColors.ink,
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  if (categories.isNotEmpty)
                    Text(
                      categories.join('・'),
                      style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                    ),
                  const SizedBox(height: 3),
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: s.cost == 0 ? '決意の消費なし' : '決意 ${s.cost}',
                          style: TextStyle(
                            color: AppColors.raspberry,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (changed) ...[
                          const TextSpan(text: '  '),
                          TextSpan(
                            text: '${s.baseCost}',
                            style: const TextStyle(
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                        ],
                        if (short > 0) TextSpan(text: '  あと$short足りません'),
                      ],
                    ),
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
                  ),
                  if (changed)
                    for (final note in s.notes)
                      Text(
                        note,
                        style: TextStyle(
                          color: AppColors.inkSoft,
                          fontSize: 11.5,
                        ),
                      ),
                  for (final c in s.conditions)
                    Text(
                      '${c.met ? '✓' : '×'} ${c.text}',
                      style: TextStyle(
                        color: c.met ? AppColors.inkSoft : AppColors.danger,
                        fontSize: 12,
                        height: 1.5,
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            FilledButton(
              onPressed: onLearn,
              child: Text(learning ? '記録中…' : '習得'),
            ),
          ],
        ),
      ),
    );
  }
}
