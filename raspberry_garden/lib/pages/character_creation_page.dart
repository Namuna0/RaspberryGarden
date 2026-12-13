import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/character_creation.dart';
import '../services/creation_draft_store.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/clipboard.dart';
import '../widgets/creation/creation_parts.dart';
import '../widgets/creation/creation_pickers.dart';
import '../widgets/data/data_text_view.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 作成の段階。
enum CreationStep {
  basics('基本', Icons.badge_rounded),
  race('種族', Icons.pets_rounded),
  abilities('能力値', Icons.auto_awesome_rounded),
  elements('属性', Icons.water_drop_rounded),
  classes('クラス', Icons.school_rounded),
  confirm('確認', Icons.favorite_rounded);

  const CreationStep(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// キャラクター作成。ルール（キャラクター作成）の順に、基本・種族・能力値・属性値・クラスを決めて、
/// Bot のステータスと同じ計算で確かめ、まだ無い名前なら Bot に登録する。作りかけは端末に保存する。
class CharacterCreationPage extends StatefulWidget {
  const CharacterCreationPage({
    super.key,
    required this.session,
    this.onOpenMenu,
    this.onCreated,
    this.store = const CreationDraftStore(),
  });

  final AppSession session;
  final VoidCallback? onOpenMenu;

  /// 登録できたとき（ステータスの画面を開くなど）。
  final ValueChanged<String>? onCreated;
  final CreationDraftStore store;

  @override
  State<CharacterCreationPage> createState() => _CharacterCreationPageState();
}

/// 能力値・属性値の、どの欄を入れているか。
enum _Column { base, growth, title, race }

class _CharacterCreationPageState extends State<CharacterCreationPage> {
  CreationData? _data;
  Object? _error;
  CharacterDraft _draft = CharacterDraft();
  CreationStep _step = CreationStep.basics;
  _Column _abilityColumn = _Column.base;
  _Column _elementColumn = _Column.base;
  bool _registering = false;
  Timer? _saveTimer;
  final _scroll = ScrollController();

  late final _nameCtrl = TextEditingController();
  late final _genderCtrl = TextEditingController();
  late final _birthCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _saveTimer?.cancel();
    _scroll.dispose();
    _nameCtrl.dispose();
    _genderCtrl.dispose();
    _birthCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final saved = await widget.store.load();
      final data = await widget.session.creation.data();
      if (!mounted) return;
      setState(() {
        _data = data;
        if (saved != null) _useDraft(saved);
      });
    } catch (e) {
      debugPrint('creation load error: $e');
      if (mounted) setState(() => _error = e);
    }
  }

  void _useDraft(CharacterDraft draft) {
    _draft = draft;
    _nameCtrl.text = draft.name;
    _genderCtrl.text = draft.gender;
    _birthCtrl.text = draft.birthPlace;
  }

  /// 変えたら画面を描き直し、少し待ってから端末に保存する。
  void _change(void Function() update) {
    setState(update);
    _saveTimer?.cancel();
    _saveTimer = Timer(
      const Duration(milliseconds: 400),
      () => widget.store.save(_draft),
    );
  }

  void _go(CreationStep step) {
    FocusScope.of(context).unfocus();
    setState(() => _step = step);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<String?> _detail(String name) => widget.session.database.text(name);

  void _showDetail(String name) => showCreationDetail(context, name, _detail);

  @override
  Widget build(BuildContext context) {
    final data = _data;
    return GardenPage(
      header: PageHeader(
        title: 'キャラクター作成',
        icon: Icons.person_add_alt_1_rounded,
        onMenu: widget.onOpenMenu,
      ),
      body: data == null ? _loading() : _content(CreationSheet(_draft, data)),
      footer: data == null
          ? const []
          : [const SizedBox(height: 8), _footer(CreationSheet(_draft, data))],
    );
  }

  Widget _loading() {
    return Center(
      child: _error == null
          ? const CircularProgressIndicator()
          : Container(
              padding: const EdgeInsets.all(18),
              decoration: glassCard(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    failureText('作成用のデータを読み込めませんでした', _error!),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  TextButton(onPressed: _load, child: const Text('もう一度読み込む')),
                ],
              ),
            ),
    );
  }

  Widget _content(CreationSheet sheet) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _StepBar(current: _step, onSelect: _go),
        const SizedBox(height: 8),
        Expanded(
          child: Container(
            decoration: glassCard(),
            clipBehavior: Clip.antiAlias,
            child: ListView(
              key: ValueKey(_step),
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(12, 14, 12, 20),
              children: switch (_step) {
                CreationStep.basics => _basics(sheet),
                CreationStep.race => _race(sheet),
                CreationStep.abilities => _abilities(sheet),
                CreationStep.elements => _elements(sheet),
                CreationStep.classes => _classes(sheet),
                CreationStep.confirm => _confirm(sheet),
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _footer(CreationSheet sheet) {
    final index = _step.index;
    final last = _step == CreationStep.confirm;
    return Row(
      children: [
        if (index > 0) ...[
          GlassPillButton(
            label: '戻る',
            icon: Icons.chevron_left_rounded,
            onPressed: () => _go(CreationStep.values[index - 1]),
          ),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: last
              ? GradientPillButton(
                  label: _registering ? '登録しています…' : 'このキャラクターを登録する',
                  icon: Icons.favorite_rounded,
                  onPressed: _registering || !sheet.canRegister
                      ? null
                      : () => _register(sheet),
                )
              : GradientPillButton(
                  label: '次へ：${CreationStep.values[index + 1].label}',
                  icon: Icons.chevron_right_rounded,
                  onPressed: () => _go(CreationStep.values[index + 1]),
                ),
        ),
      ],
    );
  }

  // ───────── 基本 ─────────

  List<Widget> _basics(CreationSheet sheet) {
    final data = sheet.data;
    return [
      CreationSection(
        title: '名前',
        hint: 'ラズベリアの世界での、あなたの分身の名前。空白は使えません。',
        child: TextField(
          controller: _nameCtrl,
          decoration: _field('例：冒険者トニー'),
          onChanged: (v) => _change(() => _draft.name = v),
        ),
      ),
      CreationSection(
        title: '性別',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final g in creationGenders)
                  PetalChip(
                    label: g,
                    selected: _draft.gender == g,
                    onTap: () => _change(() {
                      _draft.gender = g;
                      _genderCtrl.text = g;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _genderCtrl,
              decoration: _field('自由に書いてもかまいません'),
              onChanged: (v) => _change(() => _draft.gender = v),
            ),
          ],
        ),
      ),
      CreationSection(
        title: 'ライフパス',
        hint: 'どんな環境で生まれ育ったか・どんな性格か。$creationMaxLifePathsつまで選べます（同じものは選べません）。',
        trailing: CountBadge(
          count: _draft.lifePaths.length,
          max: creationMaxLifePaths,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final name in _draft.lifePaths)
              _ChosenCard(
                title: name,
                sub: [
                  data.lifePath(name)?.bonusSummary ?? '',
                  ...?data.lifePath(name)?.effects,
                ].where((t) => t.isNotEmpty).join('\n'),
                onDetail: () => _showDetail(name),
                onRemove: () => _change(() => _draft.lifePaths.remove(name)),
              ),
            if (_draft.lifePaths.any(
              (n) => data.lifePath(n)?.restricted == true,
            ))
              const _RestrictedNote(
                '※ 習得条件のある（通常は選べない）ライフパスがあります。「詳しく見る」で条件を確かめてください。',
              ),
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: PetalChip(
                label: 'ライフパスを選ぶ',
                icon: Icons.add_rounded,
                selected: false,
                onTap: () => _pickLifePaths(data),
              ),
            ),
          ],
        ),
      ),
      CreationSection(
        title: 'バースプレイス',
        hint: 'キャラクターの出身地。出身地ごとに、作成のときの効果があります。',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (data.birthPlace(_draft.birthPlace) case final place?) ...[
              _ChosenCard(
                title: place.name,
                sub: place.summary,
                onDetail: () => _showDetail(place.name),
                onRemove: () => _change(() {
                  _draft.birthPlace = '';
                  _birthCtrl.clear();
                }),
              ),
              if (place.restricted)
                _RestrictedNote('※ 習得条件のある出身地です：${place.conditions}'),
              if (place.applied.freeSkills.isNotEmpty) ...[
                const Padding(
                  padding: EdgeInsets.only(top: 2, bottom: 6),
                  child: Text(
                    '決意を消費せずに習得できるスキル（タップで外せます）',
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                  ),
                ),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final skill in place.applied.freeSkills)
                      PetalChip(
                        label: '《$skill》',
                        icon: Icons.translate_rounded,
                        selected: !_draft.declinedFreeSkills.contains(skill),
                        onTap: () => _change(() {
                          if (!_draft.declinedFreeSkills.remove(skill)) {
                            _draft.declinedFreeSkills.add(skill);
                          }
                        }),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ],
            if (data.birthPlaces.isNotEmpty)
              Align(
                alignment: Alignment.centerLeft,
                child: PetalChip(
                  label: data.birthPlace(_draft.birthPlace) == null
                      ? 'バースプレイスを選ぶ'
                      : 'バースプレイスを選び直す',
                  icon: Icons.add_rounded,
                  selected: false,
                  onTap: () => _pickBirthPlace(data),
                ),
              ),
            if (data.birthPlace(_draft.birthPlace) == null) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _birthCtrl,
                decoration: _field(
                  data.birthPlaces.isEmpty
                      ? '出身地の名前'
                      : '一覧に無い出身地は、ここに書いてもかまいません',
                ),
                onChanged: (v) => _change(() => _draft.birthPlace = v),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Future<void> _pickBirthPlace(CreationData data) async {
    final chosen = await showModalBottomSheet<CreationBirthPlace>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => BirthPlacePickerSheet(
        birthPlaces: data.birthPlaces,
        selected: _draft.birthPlace.trim(),
        onChoose: (b) => Navigator.of(sheetContext).pop(b),
        onDetail: _showDetail,
      ),
    );
    if (chosen != null && mounted) {
      _change(() {
        _draft.birthPlace = chosen.name;
        _birthCtrl.text = chosen.name;
      });
    }
  }

  Future<void> _pickLifePaths(CreationData data) async {
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => LifePathPickerSheet(
        lifePaths: data.lifePaths,
        selected: _draft.lifePaths,
        onDone: (list) => Navigator.of(sheetContext).pop(list),
        onDetail: _showDetail,
      ),
    );
    if (picked != null && mounted) {
      _change(() => _draft.lifePaths = [...picked]);
    }
  }

  // ───────── 種族 ─────────

  List<Widget> _race(CreationSheet sheet) {
    final race = sheet.race;
    return [
      CreationSection(
        title: '種族',
        hint: '種族ごとに、能力値・属性値の倍率と、種族スキル・種族特性が決まります。',
        child: race == null
            ? Center(
                child: PetalChip(
                  label: '種族を選ぶ',
                  icon: Icons.add_rounded,
                  selected: false,
                  onTap: () => _pickRace(sheet.data),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _ChosenCard(
                    title: race.name,
                    sub: [
                      if (race.kinds.isNotEmpty) race.kinds.join('・'),
                      race.bonusSummary,
                    ].where((s) => s.isNotEmpty).join('　'),
                    onDetail: () => _showDetail(race.name),
                  ),
                  if (race.restricted)
                    const _RestrictedNote(
                      '※ 通常は選べない（習得条件のある）種族です。「詳しく見る」で条件を確かめてください。',
                    ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () => _pickRace(sheet.data),
                      icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                      label: const Text('種族を選び直す'),
                    ),
                  ),
                ],
              ),
      ),
      if (race != null) ...[
        CreationSection(
          title: '種族スキル',
          hint: '$creationMaxRaceSkillsつまで選べます。長押しで説明を見られます。',
          trailing: CountBadge(
            count: _draft.raceSkills.length,
            max: creationMaxRaceSkills,
          ),
          child: _chipWrap(
            sheet.raceSkillChoices,
            selected: _draft.raceSkills,
            max: creationMaxRaceSkills,
            onToggle: (s) => _change(
              () => _toggle(_draft.raceSkills, s, creationMaxRaceSkills),
            ),
          ),
        ),
        CreationSection(
          title: '種族特性',
          hint: '特性は、そのキャラクターが生まれつき持っている力です。',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (sheet.fixedTraits.isNotEmpty) ...[
                const _SmallLabel('習得する特性'),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final t in sheet.fixedTraits)
                      PetalChip(
                        label: t,
                        selected: true,
                        onTap: () {},
                        onLongPress: () => _showDetail(t),
                      ),
                  ],
                ),
              ],
              for (final group in sheet.traitChoices) ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _SmallLabel(
                        group.count >= group.choices.length
                            ? '${group.from}の特性（すべて習得）'
                            : '${group.from}の特性から${group.count}つ選ぶ',
                      ),
                    ),
                    if (group.count < group.choices.length)
                      CountBadge(
                        count: _draft.chosenTraits
                            .where(group.choices.contains)
                            .length,
                        max: group.count,
                      ),
                  ],
                ),
                if (group.count >= group.choices.length)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in group.choices)
                        PetalChip(
                          label: t,
                          selected: true,
                          onTap: () {},
                          onLongPress: () => _showDetail(t),
                        ),
                    ],
                  )
                else
                  _chipWrap(
                    group.choices,
                    selected: _draft.chosenTraits
                        .where(group.choices.contains)
                        .toList(),
                    max: group.count,
                    onToggle: (t) => _change(() {
                      if (_draft.chosenTraits.remove(t)) return;
                      final picked = _draft.chosenTraits
                          .where(group.choices.contains)
                          .length;
                      if (picked < group.count) _draft.chosenTraits.add(t);
                    }),
                  ),
              ],
              if (sheet.fixedTraits.isEmpty && sheet.traitChoices.isEmpty)
                const Text(
                  'この種族には特性がありません。',
                  style: TextStyle(color: AppColors.inkSoft),
                ),
            ],
          ),
        ),
      ],
    ];
  }

  Future<void> _pickRace(CreationData data) async {
    final chosen = await showModalBottomSheet<CreationRace>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => RacePickerSheet(
        races: data.races,
        selected: _draft.race,
        onChoose: (r) => Navigator.of(sheetContext).pop(r),
        onDetail: _showDetail,
      ),
    );
    if (chosen != null && mounted && chosen.name != _draft.race) {
      _change(() => _draft.chooseRace(chosen));
    }
  }

  // ───────── 能力値 ─────────

  List<Widget> _abilities(CreationSheet sheet) {
    final column = _abilityColumn;
    return [
      _DiceHint(
        text: 'キャラクター作成のスレッドで「基礎能力値を作成します」と宣言してダイスを振り、出た10個の値を好きな順に割り振ってください。',
        command: '!rr 10 40+2d20',
      ),
      CreationSection(
        title: '能力値',
        hint: '（基礎＋成長＋ライフパス＋クラス＋称号）×種族。ライフパスとクラスは、選んだものから自動で入ります。',
        trailing: Text(
          '基礎の合計 ${sheet.baseAbilitySum}',
          style: const TextStyle(
            color: AppColors.inkSoft,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _columnChips(
              const [_Column.base, _Column.growth, _Column.title, _Column.race],
              column,
              (c) => setState(() => _abilityColumn = c),
            ),
            const SizedBox(height: 10),
            for (final (i, a) in creationAbilities.indexed)
              _StatRow(
                label: a.name,
                total: sheet.abilities[i].total,
                detail:
                    '(${sheet.abilities[i].base}+${sheet.abilities[i].growth}+${sheet.abilities[i].life}'
                    '+${sheet.abilities[i].classValue}+${sheet.abilities[i].title})×${sheet.abilities[i].raceText}',
                cell: NumberCell(
                  // 欄を切り替えたら、入れている途中でも新しい値を出す。
                  key: ValueKey('ability-${column.name}-${a.code}'),
                  label: '${a.name}の${_columnLabel(column)}',
                  value: switch (column) {
                    _Column.base => _draft.abilityBase[a.code],
                    _Column.growth => _draft.abilityGrowth[a.code],
                    _Column.title => _draft.abilityTitle[a.code],
                    _Column.race => _draft.abilityRace[a.code] ?? 100,
                  },
                  warn:
                      column == _Column.base &&
                      !_inRange(_draft.abilityBase[a.code], baseAbilityRange),
                  onChanged: (v) => _change(() {
                    final map = switch (column) {
                      _Column.base => _draft.abilityBase,
                      _Column.growth => _draft.abilityGrowth,
                      _Column.title => _draft.abilityTitle,
                      _Column.race => _draft.abilityRace,
                    };
                    if (v == null) {
                      map.remove(a.code);
                    } else {
                      map[a.code] = v;
                    }
                  }),
                ),
              ),
          ],
        ),
      ),
      _resources(sheet),
    ];
  }

  Widget _resources(CreationSheet sheet) {
    return CreationSection(
      title: 'リソース',
      hint: 'HP＝生命×7＋筋力×3　SP＝(筋力×7＋敏捷×3)×0.1　SAN＝精神×7＋知力×3　MP＝(魔力×7＋精神×3)×0.05',
      child: Wrap(
        alignment: WrapAlignment.spaceAround,
        spacing: 8,
        runSpacing: 8,
        children: [
          ResourceBadge(label: 'HP', value: sheet.hp),
          ResourceBadge(label: 'SP', value: sheet.sp),
          ResourceBadge(label: 'SAN', value: sheet.san),
          ResourceBadge(label: 'MP', value: sheet.mp),
        ],
      ),
    );
  }

  // ───────── 属性値 ─────────

  List<Widget> _elements(CreationSheet sheet) {
    final column = _elementColumn;
    return [
      _DiceHint(
        text:
            'キャラクター作成のスレッドで「基礎属性値を作成します」と宣言してダイスを振り、出た6個の値を火〜土に好きな順で割り振ってください。光と闇はふつう0です。',
        command: '!rr 6 1d100',
      ),
      CreationSection(
        title: '属性値',
        hint: '（基礎＋称号）×種族。',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _columnChips(
              const [_Column.base, _Column.title, _Column.race],
              column,
              (c) => setState(() => _elementColumn = c),
            ),
            const SizedBox(height: 10),
            for (final (i, e) in creationElements.indexed)
              _StatRow(
                label: '${e.name}属性',
                total: sheet.elements[i].total,
                detail:
                    '(${sheet.elements[i].base}+${sheet.elements[i].title})×${sheet.elements[i].raceText}',
                cell: NumberCell(
                  key: ValueKey('element-${column.name}-${e.code}'),
                  label: '${e.name}属性の${_columnLabel(column)}',
                  value: switch (column) {
                    _Column.base => _draft.elementBase[e.code],
                    _Column.title => _draft.elementTitle[e.code],
                    _ => _draft.elementRace[e.code] ?? 100,
                  },
                  warn:
                      column == _Column.base &&
                      e.rolled &&
                      !_inRange(_draft.elementBase[e.code], baseElementRange),
                  onChanged: (v) => _change(() {
                    final map = switch (column) {
                      _Column.base => _draft.elementBase,
                      _Column.title => _draft.elementTitle,
                      _ => _draft.elementRace,
                    };
                    if (v == null) {
                      map.remove(e.code);
                    } else {
                      map[e.code] = v;
                    }
                  }),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  // ───────── クラス ─────────

  List<Widget> _classes(CreationSheet sheet) {
    final data = sheet.data;
    final kinds = <String>{
      for (final c in data.classes)
        if (c.name != generalClass) c.kind,
    }.toList();
    final rankLimit = classRankLimit(1);
    final skillCount = _draft.classSkills.length;
    return [
      CreationSection(
        title: '習得クラス',
        hint: '《一般》と、ランク1のクラスを$creationMaxExtraClassesつまで習得できます。長押しで説明を見られます。',
        trailing: CountBadge(
          count: _draft.extraClasses.length,
          max: creationMaxExtraClasses,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              children: [
                PetalChip(
                  label: generalClass,
                  selected: true,
                  icon: Icons.lock_rounded,
                  onTap: () {},
                  onLongPress: () => _showDetail(generalClass),
                ),
              ],
            ),
            for (final kind in kinds) ...[
              const SizedBox(height: 10),
              _SmallLabel(kind.isEmpty ? 'その他' : kind),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in data.classes.where(
                    (c) => c.kind == kind && c.name != generalClass,
                  ))
                    PetalChip(
                      label: c.name,
                      sub: c.rank == 1 ? null : 'ランク${c.rank}',
                      selected: _draft.extraClasses.contains(c.name),
                      enabled:
                          c.rank == 1 &&
                          _draft.extraClasses.length < creationMaxExtraClasses,
                      onTap: () => _change(() => _toggleClass(c.name)),
                      onLongPress: () => _showDetail(c.name),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
      CreationSection(
        title: '設定クラス',
        hint:
            '習得したクラスから$creationMaxAppliedClassesつまで。合計ランクは$rankLimitまで（レベル1）。設定したクラスのクラス能力値が能力値に入ります。',
        trailing: CountBadge(count: sheet.appliedRank, max: rankLimit),
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final name in _draft.classes)
              PetalChip(
                label: name,
                sub: 'ランク${data.classNamed(name)?.rank ?? 0}',
                selected: _draft.appliedClasses.contains(name),
                enabled:
                    _draft.appliedClasses.length < creationMaxAppliedClasses &&
                    sheet.appliedRank + (data.classNamed(name)?.rank ?? 0) <=
                        rankLimit,
                onTap: () => _change(
                  () => _toggle(
                    _draft.appliedClasses,
                    name,
                    creationMaxAppliedClasses,
                  ),
                ),
              ),
          ],
        ),
      ),
      CreationSection(
        title: 'スキル',
        hint:
            '習得したクラスのスキルから$creationMaxClassSkillsつまで（習得に要る決意はかかりません）。長押しで説明を見られます。',
        trailing: CountBadge(count: skillCount, max: creationMaxClassSkills),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in sheet.classSkillChoices) ...[
              _SmallLabel('《${group.className}》のスキル'),
              if (group.skills.isEmpty)
                const Text(
                  'スキルが見つかりません。',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
                )
              else
                _chipWrap(
                  group.skills,
                  selected: _draft.classSkills,
                  max: creationMaxClassSkills,
                  onToggle: (s) => _change(
                    () =>
                        _toggle(_draft.classSkills, s, creationMaxClassSkills),
                  ),
                ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    ];
  }

  void _toggleClass(String name) {
    if (_draft.extraClasses.remove(name)) {
      _draft.appliedClasses.remove(name);
      final left = {
        for (final c in _draft.classes) ...?_data?.classNamed(c)?.skills,
      };
      _draft.classSkills.removeWhere((s) => !left.contains(s));
      return;
    }
    if (_draft.extraClasses.length < creationMaxExtraClasses) {
      _draft.extraClasses.add(name);
    }
  }

  // ───────── 確認 ─────────

  List<Widget> _confirm(CreationSheet sheet) {
    final text = sheet.statusText;
    return [
      CreationSection(
        title: '確認',
        hint: '赤い印の項目は、ルールの作り方と違うところです。×の項目を直すと登録できます。',
        child: Column(
          children: [for (final check in sheet.checks) _CheckRow(check)],
        ),
      ),
      _resources(sheet),
      ?_creationEffects(sheet),
      CreationSection(
        title: 'ステータス',
        hint: '登録すると、Bot のステータス（?show sta）がこの内容になります。',
        trailing: IconButton(
          tooltip: 'ステータスをコピー',
          onPressed: () => copyToClipboard(context, text),
          icon: const Icon(
            Icons.content_copy_rounded,
            size: 18,
            color: AppColors.inkSoft,
          ),
        ),
        child: DataTextView(text: text),
      ),
      Center(
        child: TextButton.icon(
          onPressed: _startOver,
          icon: const Icon(Icons.refresh_rounded, size: 18),
          label: const Text('はじめから作り直す'),
        ),
      ),
    ];
  }

  /// 選んだライフパス・出身地の効果。自動で反映するものと、そのほか（遊ぶときに使うもの）に分けて出す。
  Widget? _creationEffects(CreationSheet sheet) {
    final sources = <(String, List<String>, CreationEffects)>[
      for (final l in sheet.chosenLifePaths) (l.name, l.effects, l.applied),
      if (sheet.birthPlace case final b?) (b.name, b.effects, b.applied),
    ];
    if (sources.isEmpty) return null;
    final applied = [
      for (final (name, _, effects) in sources)
        if (effects.summary.isNotEmpty) '《$name》${effects.summary.join('、')}',
      for (final skill in sheet.freeSkills) '《$skill》を習得（決意消費なし）',
    ];
    return CreationSection(
      title: '作成のときの効果',
      hint: '選んだライフパスとバースプレイスの効果です。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _EffectHeading('自動で反映するもの'),
          if (applied.isEmpty)
            const _EffectLine('ありません')
          else ...[
            for (final line in applied) _EffectLine(line),
            _EffectLine('合計：経験値${sheet.exp}・決意${sheet.det}', strong: true),
          ],
          const SizedBox(height: 10),
          const _EffectHeading('そのほかの効果（登録の後・遊ぶときに使うもの）'),
          for (final (name, effects, _) in sources)
            if (effects.isNotEmpty) ...[
              _EffectLine('《$name》', strong: true),
              for (final effect in effects) _EffectLine('・$effect'),
            ],
        ],
      ),
    );
  }

  Future<void> _startOver() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('はじめから作り直しますか？'),
        content: const Text('入れた内容はすべて消えます。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('作り直す'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await widget.store.clear();
    setState(() => _useDraft(CharacterDraft()));
    _go(CreationStep.basics);
  }

  Future<void> _register(CreationSheet sheet) async {
    setState(() => _registering = true);
    try {
      final name = await widget.session.creation.create(
        sheet.request(widget.session.userId),
      );
      _saveTimer?.cancel();
      await widget.store.clear();
      if (!mounted) return;
      setState(() {
        _registering = false;
        _useDraft(CharacterDraft());
        _step = CreationStep.basics;
      });
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          icon: const Icon(
            Icons.favorite_rounded,
            color: AppColors.raspberry,
            size: 36,
          ),
          title: Text('《$name》を登録しました'),
          content: const Text(
            'このキャラクターでログインしました。\n'
            'キャラクター作成のスレッドで宣言し、ステータス記録に投稿するのも忘れずに。'
            'ラズベリア舞台チャンネルで「冒険開始」を宣言したら、冒険のはじまりです！',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('とじる'),
            ),
          ],
        ),
      );
      widget.onCreated?.call(name);
    } catch (e) {
      if (!mounted) return;
      setState(() => _registering = false);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(failureText('登録できませんでした', e))));
    }
  }

  // ───────── 共通の部品 ─────────

  static bool _inRange(int? v, ({int min, int max}) range) =>
      v != null && v >= range.min && v <= range.max;

  static void _toggle(List<String> list, String item, int max) {
    if (list.remove(item)) return;
    if (list.length < max) list.add(item);
  }

  Widget _chipWrap(
    List<String> items, {
    required List<String> selected,
    required int max,
    required ValueChanged<String> onToggle,
  }) {
    final full = selected.length >= max;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in items)
          PetalChip(
            label: item,
            selected: selected.contains(item),
            enabled: !full,
            onTap: () => onToggle(item),
            onLongPress: () => _showDetail(item),
          ),
      ],
    );
  }

  static String _columnLabel(_Column c) => switch (c) {
    _Column.base => '基礎',
    _Column.growth => '成長',
    _Column.title => '称号',
    _Column.race => '種族%',
  };

  Widget _columnChips(
    List<_Column> columns,
    _Column current,
    ValueChanged<_Column> onSelect,
  ) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final c in columns)
          PetalChip(
            label: _columnLabel(c),
            selected: c == current,
            onTap: () => onSelect(c),
          ),
      ],
    );
  }

  static InputDecoration _field(String hint) => InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: AppColors.cream,
    hintStyle: const TextStyle(color: AppColors.inkSoft),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.blush, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: const BorderSide(color: AppColors.raspberry, width: 2),
    ),
  );
}

/// 上の段階の印（丸い花びらを線でつなぐ）。押すとその段階へ。
class _StepBar extends StatelessWidget {
  const _StepBar({required this.current, required this.onSelect});

  final CreationStep current;
  final ValueChanged<CreationStep> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: glassCard(radius: 22),
      child: Row(
        children: [
          for (final step in CreationStep.values) ...[
            if (step.index > 0)
              Expanded(
                child: Container(
                  height: 2,
                  margin: const EdgeInsets.only(bottom: 16),
                  color: step.index <= current.index
                      ? AppColors.raspberryLight
                      : AppColors.blush,
                ),
              ),
            Tooltip(
              message: step.label,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => onSelect(step),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: step == current ? AppColors.gradient : null,
                        color: step == current
                            ? null
                            : step.index < current.index
                            ? AppColors.blush
                            : Colors.white,
                        border: Border.all(
                          color: step.index <= current.index
                              ? AppColors.raspberryLight
                              : AppColors.blush,
                          width: 1.5,
                        ),
                      ),
                      child: Icon(
                        step.icon,
                        size: 18,
                        color: step == current
                            ? Colors.white
                            : AppColors.raspberry,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      step.label,
                      style: TextStyle(
                        color: step == current
                            ? AppColors.raspberry
                            : AppColors.inkSoft,
                        fontSize: 10.5,
                        fontWeight: step == current
                            ? FontWeight.bold
                            : FontWeight.normal,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 能力値・属性値の1行（名前・入れる欄・内訳・合計）。
class _StatRow extends StatelessWidget {
  const _StatRow({
    required this.label,
    required this.cell,
    required this.detail,
    required this.total,
  });

  final String label;
  final Widget cell;
  final String detail;
  final int total;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 52,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.blush.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.ink,
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 8),
          cell,
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              detail,
              style: const TextStyle(color: AppColors.inkSoft, fontSize: 11.5),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              '$total',
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: AppColors.raspberry,
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 選んだもの（ライフパス・種族）のカード。
class _EffectHeading extends StatelessWidget {
  const _EffectHeading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.raspberry,
          fontSize: 13,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _EffectLine extends StatelessWidget {
  const _EffectLine(this.text, {this.strong = false});

  final String text;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Text(
        text,
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 13,
          fontWeight: strong ? FontWeight.bold : FontWeight.normal,
        ),
      ),
    );
  }
}

/// 習得条件のあるものを選んだときの注意書き。
class _RestrictedNote extends StatelessWidget {
  const _RestrictedNote(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 4),
      child: Text(
        text,
        style: const TextStyle(color: AppColors.danger, fontSize: 12),
      ),
    );
  }
}

class _ChosenCard extends StatelessWidget {
  const _ChosenCard({
    required this.title,
    required this.sub,
    required this.onDetail,
    this.onRemove,
  });

  final String title;
  final String sub;
  final VoidCallback onDetail;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [AppColors.blush.withValues(alpha: 0.85), Colors.white],
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.raspberryLight, width: 1.5),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.favorite_rounded,
            color: AppColors.raspberry,
            size: 20,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    style: const TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: '《$title》を詳しく見る',
            onPressed: onDetail,
            icon: const Icon(
              Icons.info_outline_rounded,
              color: AppColors.inkSoft,
              size: 20,
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: '《$title》を外す',
              onPressed: onRemove,
              icon: const Icon(
                Icons.close_rounded,
                color: AppColors.inkSoft,
                size: 20,
              ),
            ),
        ],
      ),
    );
  }
}

class _SmallLabel extends StatelessWidget {
  const _SmallLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          color: AppColors.raspberry,
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

/// ダイスの振り方の案内（コマンドはコピーできる）。
class _DiceHint extends StatelessWidget {
  const _DiceHint({required this.text, required this.command});

  final String text;
  final String command;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: AppColors.blush.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const Icon(Icons.casino_rounded, color: AppColors.raspberry),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontSize: 12.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  command,
                  style: const TextStyle(
                    color: AppColors.raspberry,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'ダイスのコマンドをコピー',
            onPressed: () => copyToClipboard(context, command),
            icon: const Icon(
              Icons.content_copy_rounded,
              size: 18,
              color: AppColors.inkSoft,
            ),
          ),
        ],
      ),
    );
  }
}

/// 確認の1行。
class _CheckRow extends StatelessWidget {
  const _CheckRow(this.check);

  final CreationCheck check;

  @override
  Widget build(BuildContext context) {
    final icon = check.ok
        ? Icons.check_circle_rounded
        : check.blocking
        ? Icons.cancel_rounded
        : Icons.error_rounded;
    final color = check.ok ? AppColors.raspberryLight : AppColors.danger;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  check.label,
                  style: const TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (!check.ok)
                  Text(
                    check.detail,
                    style: const TextStyle(
                      color: AppColors.danger,
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
