import 'package:flutter/material.dart';

import '../../models/character_creation.dart';
import '../../theme/app_theme.dart';
import '../garden_popup.dart';
import 'creation_parts.dart';

/// 下から出す選択の窓の外枠（見出し・検索欄・中身・下のボタン）。
class _PickerShell extends StatelessWidget {
  const _PickerShell({
    required this.title,
    required this.search,
    required this.child,
    this.footer,
  });

  final String title;
  final TextEditingController search;
  final Widget child;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: GardenPopup(
          height: MediaQuery.of(context).size.height * 0.8,
          margin: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                child: Text(
                  title,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  controller: search,
                  decoration: InputDecoration(
                    hintText: '名前で探す',
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.cream,
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: AppColors.inkSoft,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(color: AppColors.blush),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(20),
                      borderSide: BorderSide(
                        color: AppColors.blush,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: child),
              if (footer != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                  child: footer,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _groupTitle(String text) => Padding(
  padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
  child: Text(
    text,
    style: TextStyle(
      color: AppColors.raspberry,
      fontSize: 13.5,
      fontWeight: FontWeight.bold,
    ),
  ),
);

/// 種族を選ぶ窓。人間・獣人などに分けて並べる。
class RacePickerSheet extends StatefulWidget {
  const RacePickerSheet({
    super.key,
    required this.races,
    required this.selected,
    required this.onChoose,
    required this.onDetail,
  });

  final List<CreationRace> races;
  final String? selected;
  final ValueChanged<CreationRace> onChoose;
  final ValueChanged<String> onDetail;

  @override
  State<RacePickerSheet> createState() => _RacePickerSheetState();
}

class _RacePickerSheetState extends State<RacePickerSheet> {
  final _search = TextEditingController();

  static const _groups = ['人間', '獣人', '魔法生物', '精神体', '非生物', '神族', 'その他'];

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    final shown = widget.races
        .where((r) => query.isEmpty || r.name.contains(query))
        .toList();
    return _PickerShell(
      title: '種族を選ぶ',
      search: _search,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          for (final group in _groups)
            if (shown.where((r) => r.group == group).toList() case final races
                when races.isNotEmpty) ...[
              _groupTitle(group),
              for (final race in races)
                _PickerTile(
                  title: race.name,
                  sub: race.bonusSummary,
                  badge: race.unselectable
                      ? '通常選択不可'
                      : race.restricted
                      ? '条件あり'
                      : null,
                  locked: race.unselectable,
                  selected: race.name == widget.selected,
                  onTap: () => widget.onChoose(race),
                  onDetail: () => widget.onDetail(race.name),
                ),
            ],
          if (shown.isEmpty)
            Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  '見つかりませんでした。',
                  style: TextStyle(color: AppColors.inkSoft),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// ライフパスを選ぶ窓（2つまで）。性格・経歴などに分けて並べる。
class LifePathPickerSheet extends StatefulWidget {
  const LifePathPickerSheet({
    super.key,
    required this.lifePaths,
    required this.selected,
    required this.onDone,
    required this.onDetail,
  });

  final List<CreationLifePath> lifePaths;
  final List<String> selected;
  final ValueChanged<List<String>> onDone;
  final ValueChanged<String> onDetail;

  @override
  State<LifePathPickerSheet> createState() => _LifePathPickerSheetState();
}

class _LifePathPickerSheetState extends State<LifePathPickerSheet> {
  final _search = TextEditingController();
  late final List<String> _picked = [...widget.selected];

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _toggle(String name) {
    setState(() {
      if (!_picked.remove(name) && _picked.length < creationMaxLifePaths) {
        _picked.add(name);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    final shown = widget.lifePaths
        .where((l) => query.isEmpty || l.name.contains(query))
        .toList();
    final groups = <String>{
      for (final l in widget.lifePaths)
        if (l.group.isNotEmpty) l.group,
    }.toList();
    return _PickerShell(
      title: 'ライフパスを選ぶ（$creationMaxLifePathsつまで）',
      search: _search,
      footer: Row(
        children: [
          CountBadge(count: _picked.length, max: creationMaxLifePaths),
          const SizedBox(width: 12),
          Expanded(
            child: GradientPillButton(
              label: '決める',
              icon: Icons.check_rounded,
              onPressed: () => widget.onDone(_picked),
            ),
          ),
        ],
      ),
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          for (final group in [...groups, ''])
            if (shown.where((l) => l.group == group).toList() case final items
                when items.isNotEmpty) ...[
              _groupTitle(group.isEmpty ? 'その他' : group),
              for (final l in items)
                _PickerTile(
                  title: l.name,
                  sub: l.bonusSummary,
                  badge: l.unselectable
                      ? '通常選択不可'
                      : l.restricted
                      ? '条件あり'
                      : null,
                  selected: _picked.contains(l.name),
                  // 前に選んだ作りかけに入っていたら、外すことはできる
                  locked: l.unselectable && !_picked.contains(l.name),
                  enabled:
                      _picked.contains(l.name) ||
                      _picked.length < creationMaxLifePaths,
                  onTap: () => _toggle(l.name),
                  onDetail: () => widget.onDetail(l.name),
                ),
            ],
        ],
      ),
    );
  }
}

/// バースプレイス（出身地）を選ぶ窓。条件の無いものと、条件のあるものに分けて並べる。
class BirthPlacePickerSheet extends StatefulWidget {
  const BirthPlacePickerSheet({
    super.key,
    required this.birthPlaces,
    required this.selected,
    required this.onChoose,
    required this.onDetail,
  });

  final List<CreationBirthPlace> birthPlaces;
  final String? selected;
  final ValueChanged<CreationBirthPlace> onChoose;
  final ValueChanged<String> onDetail;

  @override
  State<BirthPlacePickerSheet> createState() => _BirthPlacePickerSheetState();
}

class _BirthPlacePickerSheetState extends State<BirthPlacePickerSheet> {
  final _search = TextEditingController();

  @override
  void initState() {
    super.initState();
    _search.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    final shown = widget.birthPlaces
        .where((b) => query.isEmpty || b.name.contains(query))
        .toList();
    return _PickerShell(
      title: 'バースプレイスを選ぶ',
      search: _search,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 12),
        children: [
          for (final (title, restricted) in const [
            ('出身地', false),
            ('条件のある出身地', true),
          ])
            if (shown.where((b) => b.restricted == restricted).toList()
                case final places when places.isNotEmpty) ...[
              _groupTitle(title),
              for (final place in places)
                _PickerTile(
                  title: place.name,
                  sub: place.summary,
                  badge: place.restricted ? '条件あり' : null,
                  selected: place.name == widget.selected,
                  onTap: () => widget.onChoose(place),
                  onDetail: () => widget.onDetail(place.name),
                ),
            ],
          if (shown.isEmpty)
            Padding(
              padding: EdgeInsets.all(24),
              child: Center(
                child: Text(
                  '見つかりませんでした。',
                  style: TextStyle(color: AppColors.inkSoft),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.title,
    required this.sub,
    required this.selected,
    required this.onTap,
    required this.onDetail,
    this.badge,
    this.enabled = true,
    this.locked = false,
  });

  /// 通常は選べない（灰色にして、押せなくする。詳しくは見られる）。
  final bool locked;
  final String title;
  final String sub;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDetail;
  final String? badge;
  final bool enabled;

  static const _lockedFill = Color(0xFFD9D6D8);
  static const _lockedEdge = Color(0xFFC4C0C3);
  static const _lockedText = Color(0xFF6F6A6D);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
      child: Opacity(
        opacity: enabled || locked ? 1 : 0.5,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: enabled && !locked ? onTap : null,
            child: Ink(
              padding: const EdgeInsets.fromLTRB(14, 10, 4, 10),
              decoration: BoxDecoration(
                color: locked
                    ? _lockedFill
                    : selected
                    ? AppColors.blush.withValues(alpha: 0.75)
                    : Colors.white.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: locked
                      ? _lockedEdge
                      : selected
                      ? AppColors.raspberry
                      : AppColors.blush,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    locked
                        ? Icons.lock_rounded
                        : selected
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    color: locked ? _lockedText : AppColors.raspberry,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: TextStyle(
                                  color: locked ? _lockedText : AppColors.ink,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (badge case final badge?) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 1,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.inkSoft.withValues(
                                    alpha: 0.15,
                                  ),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  badge,
                                  style: TextStyle(
                                    color: AppColors.inkSoft,
                                    fontSize: 11,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        if (sub.isNotEmpty)
                          Text(
                            sub,
                            style: TextStyle(
                              color: locked ? _lockedText : AppColors.inkSoft,
                              fontSize: 12,
                            ),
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
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
