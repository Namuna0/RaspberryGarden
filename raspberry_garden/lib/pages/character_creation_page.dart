import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/character_creation_api.dart';
import '../models/character_creation.dart';
import '../services/creation_draft_store.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../utils/clipboard.dart';
import '../widgets/character/character_icon.dart';
import '../widgets/creation/creation_parts.dart';
import '../widgets/creation/creation_pickers.dart';
import '../widgets/data/data_text_view.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 作成の段階。
/// 決める順は ①能力値・属性値 ②ライフパス・バースプレイス ③種族（スキル・特性） ④クラス（スキル）。
/// 名前と性別は最後の確認で決める。
enum CreationStep {
  abilities('能力値', Icons.casino_rounded),
  background('ライフパス', Icons.auto_stories_rounded),
  race('種族', Icons.pets_rounded),
  classes('クラス', Icons.school_rounded),
  confirm('確認', Icons.favorite_rounded);

  const CreationStep(this.label, this.icon);

  final String label;
  final IconData icon;
}

/// キャラクター作成。能力値・属性値（ダイス）→ライフパス・バースプレイス→種族→クラスの順に決めて、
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

class _CharacterCreationPageState extends State<CharacterCreationPage> {
  CreationData? _data;
  Object? _error;
  CharacterDraft _draft = CharacterDraft();
  CreationStep _step = CreationStep.abilities;

  /// 入れ替えるために選んだ能力値・属性値（code）。もう1つ押すと入れ替わる。
  String? _swapAbility;
  String? _swapElement;

  /// 上の能力値の一覧を開いているか（閉じるとリソースだけ出す）。
  bool _statsOpen = true;
  bool _registering = false;
  Timer? _saveTimer;
  final _scroll = ScrollController();

  late final _nameCtrl = TextEditingController();
  late final _genderCtrl = TextEditingController();
  late final _iconCtrl = TextEditingController();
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
    _iconCtrl.dispose();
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
    _iconCtrl.text = draft.iconUrl;
    _birthCtrl.text = draft.birthPlace;
  }

  /// 変えたら画面を描き直し、少し待ってから端末に保存する。
  void _change(void Function() update) {
    setState(() {
      update();
      // クラスやライフパスを変えて習得条件を満たさなくなったスキルは外す
      if (_data case final data?) CreationSheet(_draft, data).pruneSkills();
    });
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
              decoration: descriptionCard(),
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
        const SizedBox(height: 6),
        // どの段階でも、能力値とリソースを見られるようにする
        _StatsPanel(
          sheet: sheet,
          open: _statsOpen,
          onToggle: () => setState(() => _statsOpen = !_statsOpen),
        ),
        const SizedBox(height: 6),
        Expanded(
          // 各 CreationSection にだけ紙面を敷く（外側に枠を重ねない）。幅は上の段階の印とそろえる。
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: ListView(
              key: ValueKey(_step),
              controller: _scroll,
              padding: const EdgeInsets.only(bottom: 20),
              children: switch (_step) {
                CreationStep.abilities => _abilities(sheet),
                CreationStep.background => _background(sheet),
                CreationStep.race => _race(sheet),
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

  // ───────── 名前・性別（確認の段階で決める） ─────────

  List<Widget> _identity() {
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
        title: '顔アイコン（任意）',
        hint:
            '画像の URL（https://）を入れると、登録の後にチャット・冒険・バトルの顔になります。あとからステータスの画面でも変えられます。',
        child: CharacterIconField(
          controller: _iconCtrl,
          name: _draft.name,
          onChanged: (v) => _change(() => _draft.iconUrl = v),
        ),
      ),
    ];
  }

  // ───────── ライフパス・バースプレイス ─────────

  List<Widget> _background(CreationSheet sheet) {
    final data = sheet.data;
    return [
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
              (n) => data.lifePath(n)?.unselectable == true,
            ))
              const _RestrictedNote(
                '※ 通常選択不可のライフパスがあります。このままでは登録できないので、外してください。',
              )
            else if (_draft.lifePaths.any(
              (n) => data.lifePath(n)?.restricted == true,
            ))
              const _RestrictedNote('※ 習得条件のあるライフパスがあります。「詳しく見る」で条件を確かめてください。'),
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
                Padding(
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
                  if (race.unselectable)
                    const _RestrictedNote(
                      '※ 通常選択不可の種族です。このままでは登録できないので、選び直してください。',
                    )
                  else if (race.restricted)
                    const _RestrictedNote('※ 習得条件のある種族です。「詳しく見る」で条件を確かめてください。'),
                  if (race.settings.isNotEmpty)
                    _RestrictedNote('※ 設定の制限：${race.settings.join('、')}'),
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
          hint:
              '${sheet.requiredRaceSkills}つ選んでください（選び終えるまで登録できません）。長押しで説明を見られます。',
          trailing: CountBadge(
            count: _draft.raceSkills.length,
            max: sheet.requiredRaceSkills,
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
                Text(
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

  // ───────── 能力値・属性値（ダイス） ─────────

  List<Widget> _abilities(CreationSheet sheet) {
    final rolled = _draft.abilitiesRolled;
    final elementsRolled = _draft.elementsRolled;
    return [
      CreationSection(
        title: '能力値',
        hint:
            '（基礎＋成長＋ライフパス＋クラス＋称号）×種族。基礎はダイス（40+2d20）で決めます。'
            '成長と称号は0、ライフパス・クラス・種族は選んだものから自動で入ります。',
        trailing: rolled
            ? Text(
                '基礎の合計 ${sheet.baseAbilitySum}',
                style: TextStyle(
                  color: AppColors.inkSoft,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RollCard(
              rolled: rolled,
              dice: '40+2d20 を10回',
              hint: rolled
                  ? '出た値は、2つ押すと入れ替えられます（好きな順に割り振れます）。'
                  : 'ボタンを押すと、基礎能力値を10個まとめて振ります（振れるのは1回だけ）。',
              onRoll: () => _change(() {
                _draft.rollAbilities();
                _swapAbility = null;
              }),
            ),
            const SizedBox(height: 6),
            for (final (i, a) in creationAbilities.indexed)
              _StatRow(
                label: a.name,
                total: sheet.abilities[i].total,
                detail:
                    '(${sheet.abilities[i].base}+${sheet.abilities[i].growth}+${sheet.abilities[i].life}'
                    '+${sheet.abilities[i].classValue}+${sheet.abilities[i].title})×${sheet.abilities[i].raceText}',
                cell: _BaseChip(
                  key: ValueKey('base-${a.code}'),
                  label: '${a.name}の基礎',
                  value: _draft.abilityBase[a.code],
                  selected: _swapAbility == a.code,
                  onTap: rolled
                      ? () => _tapSwap(
                          a.code,
                          _swapAbility,
                          (v) => _swapAbility = v,
                          _draft.swapAbilities,
                        )
                      : null,
                ),
              ),
          ],
        ),
      ),
      CreationSection(
        title: '属性値',
        hint: '（基礎＋称号）×種族。基礎はダイス（1d100）で火〜土の6つを決めます。光と闇は0、称号は0です。',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _RollCard(
              rolled: elementsRolled,
              dice: '1d100 を6回',
              hint: elementsRolled
                  ? '出た値は、2つ押すと入れ替えられます（火〜土に好きな順で割り振れます）。'
                  : 'ボタンを押すと、火〜土の基礎属性値を6個まとめて振ります（振れるのは1回だけ）。',
              onRoll: () => _change(() {
                _draft.rollElements();
                _swapElement = null;
              }),
            ),
            const SizedBox(height: 6),
            for (final (i, e) in creationElements.indexed)
              _StatRow(
                label: '${e.name}属性',
                total: sheet.elements[i].total,
                detail:
                    '(${sheet.elements[i].base}+${sheet.elements[i].title})×${sheet.elements[i].raceText}',
                cell: _BaseChip(
                  key: ValueKey('base-${e.code}'),
                  label: '${e.name}属性の基礎',
                  value: e.rolled ? _draft.elementBase[e.code] : 0,
                  selected: _swapElement == e.code,
                  onTap: elementsRolled && e.rolled
                      ? () => _tapSwap(
                          e.code,
                          _swapElement,
                          (v) => _swapElement = v,
                          _draft.swapElements,
                        )
                      : null,
                ),
              ),
          ],
        ),
      ),
    ];
  }

  /// 基礎の値を押したとき。1つ目は選ぶだけ、2つ目で入れ替える（同じものをもう一度押すと選ぶのをやめる）。
  void _tapSwap(
    String code,
    String? picked,
    void Function(String?) setPicked,
    void Function(String, String) swap,
  ) {
    if (picked == null) {
      setState(() => setPicked(code));
    } else if (picked == code) {
      setState(() => setPicked(null));
    } else {
      _change(() {
        swap(picked, code);
        setPicked(null);
      });
    }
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

  // ───────── クラス ─────────

  List<Widget> _classes(CreationSheet sheet) {
    final data = sheet.data;
    // 作成のときに選べるのはランク1のクラスだけ（ランク2以上は出さない）
    final choosable = [
      for (final c in data.classes)
        if (c.name != generalClass && c.rank == 1) c,
    ];
    final kinds = <String>{for (final c in choosable) c.kind}.toList();
    final rankLimit = classRankLimit(1);
    final skillCount = sheet.classSkillCount;
    return [
      CreationSection(
        title: '習得クラス',
        hint:
            '《一般》は必ず習得します。ほかにランク1のクラス（一般クラスの《冒険者》なども）を$creationMaxExtraClassesつまで習得できます。長押しで説明を見られます。',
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
                  for (final c in choosable.where((c) => c.kind == kind))
                    PetalChip(
                      label: c.name,
                      selected: _draft.extraClasses.contains(c.name),
                      enabled:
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
            '習得したクラスから$creationMaxAppliedClassesつまで。合計ランクは$rankLimitまで（レベル1）。《一般》はランク0なので、ランクの合計には入りません。設定したクラスのクラス能力値が能力値に入ります。',
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CountBadge(
              label: 'クラス',
              count: _draft.appliedClasses.length,
              max: creationMaxAppliedClasses,
            ),
            const SizedBox(width: 6),
            CountBadge(label: 'ランク', count: sheet.appliedRank, max: rankLimit),
          ],
        ),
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
            '習得したクラスのスキルと、そのクラスの共通スキルから$creationMaxClassSkillsつまで（ライフパスで習得するスキルも、この枠を使います）。習得に要る決意はかかりません（ほかの習得条件を満たすものだけ出ます）。長押しで説明を見られます。',
        trailing: CountBadge(count: skillCount, max: creationMaxClassSkills),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final group in sheet.classSkillChoices) ...[
              _SmallLabel(group.title),
              if (group.skills.isEmpty)
                Text(
                  '選べるスキルがありません。',
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
                )
              else
                _skillWrap(
                  group.skills,
                  selected: _draft.classSkills,
                  full: skillCount >= creationMaxClassSkills,
                  onToggle: (s) => _change(() {
                    if (!_draft.classSkills.remove(s) &&
                        skillCount < creationMaxClassSkills) {
                      _draft.classSkills.add(s);
                    }
                  }),
                ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
      for (final choice in sheet.lifePathSkillChoices)
        _lifePathSkills(choice, skillCount),
      for (final choice in sheet.bonusSkillChoices)
        _bonusSkills(choice, skillCount),
    ];
  }

  /// ライフパスで習得するスキル（《剣豪の弟子》の《リファインドスラッシュ》など）。クラススキルの枠を使う。
  Widget _lifePathSkills(
    ({
      String key,
      String lifePath,
      CreationSkillChoice choice,
      List<String> skills,
    })
    choice,
    int skillCount,
  ) {
    final picked = _draft.lifePathSkills[choice.key] ?? const <String>[];
    // まだ選んでいない欄は、選ぶとクラススキルの枠を使うので、枠が足りなければ選べない
    final full =
        picked.length >= choice.choice.choose ||
        picked.isEmpty &&
            skillCount + choice.choice.slots > creationMaxClassSkills;
    return CreationSection(
      title: '《${choice.lifePath}》で習得するスキル',
      hint:
          'クラススキルの枠を${choice.choice.slots}つ使って、'
          '${choice.choice.skills.length == 1 ? 'このスキルを習得できます。' : '${choice.choice.choose}つ選んで習得できます。'}'
          '長押しで説明を見られます。',
      trailing: CountBadge(count: picked.length, max: choice.choice.choose),
      child: choice.skills.isEmpty
          ? Text(
              '選べるスキルがありません。',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
            )
          : _skillWrap(
              choice.skills,
              selected: picked,
              full: full,
              onToggle: (s) => _change(() {
                final list = _draft.lifePathSkills.putIfAbsent(
                  choice.key,
                  () => [],
                );
                if (!list.remove(s) && !full) list.add(s);
                if (list.isEmpty) _draft.lifePathSkills.remove(choice.key);
              }),
            ),
    );
  }

  /// クラス習得時に選んで習得するスキル（ソーサラーの〈ソーサラースキル〉など）。
  Widget _bonusSkills(
    ({String className, CreationBonusSkills bonus, List<String> skills}) choice,
    int skillCount,
  ) {
    final picked = _draft.bonusSkills[choice.className] ?? const <String>[];
    final full =
        picked.length >= choice.bonus.count ||
        !choice.bonus.outsideLimit && skillCount >= creationMaxClassSkills;
    return CreationSection(
      title: '《${choice.className}》習得時のスキル',
      hint:
          '〈${choice.bonus.category}〉から${choice.bonus.count}つまで選んで習得できます。'
          '${choice.bonus.outsideLimit ? 'これは上のスキル$creationMaxClassSkillsつの数には入りません。' : ''}',
      trailing: CountBadge(count: picked.length, max: choice.bonus.count),
      child: choice.skills.isEmpty
          ? Text(
              '選べるスキルがありません。',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
            )
          : _skillWrap(
              choice.skills,
              selected: picked,
              full: full,
              onToggle: (s) => _change(() {
                final list = _draft.bonusSkills.putIfAbsent(
                  choice.className,
                  () => [],
                );
                if (!list.remove(s) && !full) list.add(s);
                if (list.isEmpty) _draft.bonusSkills.remove(choice.className);
              }),
            ),
    );
  }

  /// クラスを選ぶ・外す（外したクラスのスキルは _change で外れる）。
  void _toggleClass(String name) {
    if (_draft.extraClasses.remove(name)) {
      _draft.appliedClasses.remove(name);
      _draft.bonusSkills.remove(name);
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
      ..._identity(),
      CreationSection(
        title: '確認',
        hint: '赤い印の項目は、ルールの作り方と違うところです。×の項目を直すと登録できます。',
        child: Column(
          children: [for (final check in sheet.checks) _CheckRow(check)],
        ),
      ),
      _resources(sheet),
      _equipmentPage(sheet),
      ?_creationEffects(sheet),
      _startingItems(sheet),
      CreationSection(
        title: 'ステータス',
        hint: '登録すると、Bot のステータス（?show sta）がこの内容になります。',
        trailing: IconButton(
          tooltip: 'ステータスをコピー',
          onPressed: () => copyToClipboard(context, text),
          icon: Icon(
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

  /// 装備の画面に登録する値（HP・SP・SAN・MPの最大値と現在位置。登録のときに ?set res・?reset res・?set area で記録する）。
  Widget _equipmentPage(CreationSheet sheet) => CreationSection(
    title: '装備の画面',
    hint:
        '登録すると、装備の画面（?show eqp）のHP・SP・SAN・MPの最大値がこの値になり、今の値も最大値になります。'
        '現在位置も登録します。',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _EffectLine(
          '最大HP ${sheet.hp}・最大SP ${sheet.sp}・最大SAN ${sheet.san}・最大MP ${sheet.mp}',
        ),
        if (sheet.data.startArea.isNotEmpty)
          _EffectLine('現在位置：${sheet.data.startArea}'),
      ],
    ),
  );

  /// 初期所有品（ルールの分と、出身地・クラスで取得するもの）。アイテムごとに、入れるリストを選ぶ。
  Widget _startingItems(CreationSheet sheet) {
    final items = sheet.startingItems;
    return CreationSection(
      title: '初期所有品',
      hint:
          'はじめに持っているアイテムです。登録のときに、選んだリストへ記録します'
          '（硬貨の「所持金」は ?coin、ほかは ?stg）。',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _EffectLine('所持金：${sheet.startingZilda}ジルダ', strong: true),
          for (final item in items) ...[
            const SizedBox(height: 10),
            _EffectLine('${item.name}×${item.count}', strong: true),
            const SizedBox(height: 4),
            if (sheet.data.fixedItemLists[item.name] case final fixed?)
              Text(
                '$fixed に入ります（自動）',
                style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final list in sheet.data.itemLists(item.name))
                    PetalChip(
                      label: list,
                      selected: sheet.itemList(item.name) == list,
                      onTap: () =>
                          _change(() => _draft.itemLists[item.name] = list),
                    ),
                ],
              ),
            if (sheet.itemList(item.name) == null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  '入れるリストを選んでください',
                  style: TextStyle(color: AppColors.raspberry, fontSize: 12),
                ),
              ),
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
    _go(CreationStep.values.first);
  }

  /// 登録する。Bot がキャラクターとパスワードを作り、チャットの既存のコマンド（?set sta・?set vit…・?add sta・?set res・?coin・?stg・
  /// ?set icon）を順に処理するので、その結果（実行したコマンドと表示）を窓で見せる。
  Future<void> _register(CreationSheet sheet) async {
    // パスワードは登録の直前に決める（作りかけには保存しない）
    final password = await showDialog<String>(
      context: context,
      builder: (_) => _PasswordDialog(name: sheet.draft.name.trim()),
    );
    if (password == null || !mounted) return;
    setState(() => _registering = true);
    try {
      final request = sheet.request(widget.session.userId, password: password);
      // 顔アイコンは、使える URL のときだけ一緒に登録する（?set icon）
      if (!isCharacterIconUrl(request['iconUrl']?.toString() ?? '')) {
        request.remove('iconUrl');
      }
      final outcome = await widget.session.creation.create(request);
      await _registered(outcome.name);
    } catch (e) {
      // 返事が来なかった・「もういます」と断られたときは、登録が済んでいる（そのキャラクターでログインしている）か確かめる
      final name = sheet.draft.name.trim();
      if (e is ApiException &&
          (e.noReply || e.statusCode == 409) &&
          await widget.session.creation.loggedInAs(
            name,
            widget.session.userId,
          )) {
        await _registered(
          name,
          note: e.noReply
              ? 'サーバーの返事が遅れましたが、登録は終わっていました。'
              : 'このキャラクターは、さきほどの登録で登録が終わっていました。',
        );
        return;
      }
      if (!mounted) return;
      setState(() => _registering = false);
      final records = e is ApiException
          ? CreationOutcome.recordsOf(e.data)
          : const <String>[];
      // 途中まで登録したときは、何を登録して何ができなかったかを窓で見せる（作りかけは残しておく）
      await _showRegistration(
        title: '登録できませんでした',
        lead: failureText('登録できませんでした', e),
        records: records,
        ok: false,
      );
      if (records.isNotEmpty &&
          e is ApiException &&
          e.data?['loggedIn'] == true) {
        widget.onCreated?.call(
          e.data?['name']?.toString() ?? sheet.draft.name.trim(),
        );
      }
    }
  }

  /// 登録できたあと：作りかけを消して最初の段階に戻し、結果の窓を出す。[note] は、返事が遅れたときなどの添え書き。
  Future<void> _registered(String name, {String? note}) async {
    _saveTimer?.cancel();
    await widget.store.clear();
    if (!mounted) return;
    setState(() {
      _registering = false;
      _useDraft(CharacterDraft());
      _step = CreationStep.values.first;
    });
    await _showRegistration(
      title: '「$name」を登録しました',
      lead:
          '${note == null ? '' : '$note\nステータス・装備・所有品の画面で、登録した内容を確かめてください。\n'}'
          'このキャラクターでログインしました。次からのログインには、決めたパスワードが要ります。\n'
          'キャラクター作成のスレッドで宣言し、ステータス記録に投稿するのも忘れずに。'
          'ラズベリア舞台チャンネルで「冒険開始」を宣言したら、冒険のはじまりです！',
      // 登録できたときは、実行したコマンドの詳細は見せない（内容は各画面で確かめられる）
      records: const [],
      ok: true,
    );
    widget.onCreated?.call(name);
  }

  /// 登録の結果の窓。[records]（実行したコマンドと表示）は、登録できなかったときだけ渡す。
  Future<void> _showRegistration({
    required String title,
    required String lead,
    required List<String> records,
    required bool ok,
  }) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(
        ok ? Icons.favorite_rounded : Icons.error_outline_rounded,
        color: AppColors.raspberry,
        size: 36,
      ),
      title: Text(title),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(lead),
              if (records.isNotEmpty) ...[
                const SizedBox(height: 12),
                DataTextView(text: records.join('\n\n')),
              ],
            ],
          ),
        ),
      ),
      actions: [
        if (records.isNotEmpty)
          TextButton(
            onPressed: () =>
                copyToClipboard(dialogContext, records.join('\n\n')),
            child: const Text('コピー'),
          ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('とじる'),
        ),
      ],
    ),
  );

  // ───────── 共通の部品 ─────────

  /// スキルのチップ。full なら選んでいないものは選べない（選んだものは外せる）。
  Widget _skillWrap(
    List<String> items, {
    required List<String> selected,
    required bool full,
    required ValueChanged<String> onToggle,
  }) => Wrap(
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
    return _skillWrap(
      items,
      selected: selected,
      full: selected.length >= max,
      onToggle: onToggle,
    );
  }

  static InputDecoration _field(String hint) => InputDecoration(
    hintText: hint,
    isDense: true,
    filled: true,
    fillColor: AppColors.cream,
    hintStyle: TextStyle(color: AppColors.inkSoft),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: AppColors.blush, width: 1.5),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: AppColors.raspberry, width: 2),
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
                            ? AppColors.onAccent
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
              style: TextStyle(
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
              style: TextStyle(color: AppColors.inkSoft, fontSize: 11.5),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          SizedBox(
            width: 48,
            child: Text(
              '$total',
              textAlign: TextAlign.right,
              style: TextStyle(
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
        style: TextStyle(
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
        style: TextStyle(color: AppColors.danger, fontSize: 12),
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
          Icon(Icons.favorite_rounded, color: AppColors.raspberry, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (sub.isNotEmpty)
                  Text(
                    sub,
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: '《$title》を詳しく見る',
            onPressed: onDetail,
            icon: Icon(
              Icons.info_outline_rounded,
              color: AppColors.inkSoft,
              size: 20,
            ),
          ),
          if (onRemove != null)
            IconButton(
              tooltip: '《$title》を外す',
              onPressed: onRemove,
              icon: Icon(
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
        style: TextStyle(
          color: AppColors.raspberry,
          fontSize: 12.5,
          fontWeight: FontWeight.bold,
        ),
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
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (!check.ok)
                  Text(
                    check.detail,
                    style: TextStyle(color: AppColors.danger, fontSize: 12),
                  )
                else if (check.note.isNotEmpty)
                  Text(
                    check.note,
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 段階のバーの下に出す、能力値とリソースの一覧（どの段階でも見られる）。押すと能力値をたたむ。
class _StatsPanel extends StatelessWidget {
  const _StatsPanel({
    required this.sheet,
    required this.open,
    required this.onToggle,
  });

  final CreationSheet sheet;
  final bool open;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final resources = [
      ('HP', sheet.hp),
      ('SP', sheet.sp),
      ('SAN', sheet.san),
      ('MP', sheet.mp),
    ];
    final abilities = sheet.abilities;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onToggle,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
          decoration: descriptionCard(),
          child: Column(
            children: [
              Row(
                children: [
                  for (final (label, value) in resources)
                    Expanded(
                      child: _StatCell(
                        label: label,
                        value: value,
                        strong: true,
                      ),
                    ),
                  Icon(
                    open
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.inkSoft,
                    size: 20,
                    semanticLabel: open ? '能力値をたたむ' : '能力値を開く',
                  ),
                ],
              ),
              if (open) ...[
                Divider(height: 10, color: AppColors.blush),
                for (final row in [
                  abilities.sublist(0, 5),
                  abilities.sublist(5),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 20),
                    child: Row(
                      children: [
                        for (final a in row)
                          Expanded(
                            child: _StatCell(label: a.name, value: a.total),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// 一覧の1つ（名前と値）。
class _StatCell extends StatelessWidget {
  const _StatCell({
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final int value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(color: AppColors.inkSoft, fontSize: 10.5),
          ),
          Text(
            '$value',
            style: TextStyle(
              color: strong ? AppColors.raspberry : AppColors.ink,
              fontSize: strong ? 15 : 13.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

/// ダイスを振るボタンと案内。振った後はボタンを出さない（振れるのは1回だけ）。
class _RollCard extends StatelessWidget {
  const _RollCard({
    required this.rolled,
    required this.dice,
    required this.hint,
    required this.onRoll,
  });

  final bool rolled;

  /// 振るダイス（例：40+2d20 を10回）。
  final String dice;
  final String hint;
  final VoidCallback onRoll;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      decoration: BoxDecoration(
        color: AppColors.blush.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.casino_rounded, color: AppColors.raspberry),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  rolled ? 'ダイスを振りました（$dice）' : dice,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            hint,
            style: TextStyle(color: AppColors.ink, fontSize: 12.5, height: 1.5),
          ),
          if (!rolled) ...[
            const SizedBox(height: 8),
            GradientPillButton(
              label: 'ダイスを振る',
              icon: Icons.casino_rounded,
              onPressed: onRoll,
            ),
          ],
        ],
      ),
    );
  }
}

/// 基礎の値（手では入れない）。振った後は押して選び、もう1つ押すと入れ替わる。
class _BaseChip extends StatelessWidget {
  const _BaseChip({
    super.key,
    required this.label,
    required this.value,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int? value;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      button: onTap != null,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 58,
            padding: const EdgeInsets.symmetric(vertical: 7),
            decoration: BoxDecoration(
              gradient: selected ? AppColors.gradient : null,
              color: selected ? null : AppColors.cream,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.raspberry : AppColors.blush,
                width: 1.5,
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (onTap != null && !selected)
                  Icon(
                    Icons.swap_vert_rounded,
                    size: 13,
                    color: AppColors.inkSoft,
                  ),
                // 3桁（100）でも、枠からはみ出さないように縮める
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      value?.toString() ?? '—',
                      style: TextStyle(
                        color: selected ? AppColors.onAccent : AppColors.ink,
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 登録の前に、このキャラクターのパスワードを決める窓。決めたパスワードを返す（やめたら null）。
class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog({required this.name});

  final String name;

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();
  final _again = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    _again.dispose();
    super.dispose();
  }

  void _submit() {
    final password = _password.text;
    final problem =
        creationPasswordProblem(password) ??
        (password == _again.text ? null : '確認のパスワードが違います。');
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    Navigator.of(context).pop(password);
  }

  Widget _field(TextEditingController controller, String label, Key key) =>
      TextField(
        key: key,
        controller: controller,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        maxLength: creationPasswordMax,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(labelText: label, counterText: ''),
      );

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: Icon(Icons.key_rounded, color: AppColors.raspberry, size: 36),
    title: const Text('パスワードを決める'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '「${widget.name}」でログインするときに使うパスワードです'
            '（$creationPasswordMin〜$creationPasswordMax文字・空白なし）。\n'
            '忘れると確かめる方法がないので、控えておいてください。',
          ),
          const SizedBox(height: 12),
          _field(_password, 'パスワード', const ValueKey('create-password')),
          const SizedBox(height: 8),
          _field(_again, 'パスワード（確認）', const ValueKey('create-password-again')),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(
              _error!,
              style: TextStyle(color: AppColors.danger, fontSize: 12.5),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('やめる'),
      ),
      TextButton(onPressed: _submit, child: const Text('この内容で登録する')),
    ],
  );
}
