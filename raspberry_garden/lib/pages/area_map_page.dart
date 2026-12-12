import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/area_map.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 世界地図の絵。ピンの位置は幅・高さに対する割合で持つので、同じ縦横比の大きな絵に替えてもそのまま使える。
const worldMapAsset = 'assets/images/world_map.jpg';

/// 世界地図の絵の縦横比（幅 ÷ 高さ）。
const worldMapAspect = 2000 / 953;

/// エリア情報の画面。世界地図を拡大・スクロールでき、エリアのピンに今いるキャラクターを出す。
/// ピンを動かせる人は「ピンを配置」で、エリアを選んで地図をタップするとピンを置ける。
class AreaMapPage extends StatefulWidget {
  const AreaMapPage({
    super.key,
    required this.session,
    this.active = true,
    this.onOpenMenu,
  });

  final AppSession session;

  /// 表示されているか（IndexedStack で隠れている間は読み直さない）。
  final bool active;
  final VoidCallback? onOpenMenu;

  @override
  State<AreaMapPage> createState() => _AreaMapPageState();
}

class _AreaMapPageState extends State<AreaMapPage> {
  static const _interval = Duration(seconds: 15);

  /// いちばん拡大したときの倍率（地図の高さを画面に合わせた大きさに対して）。
  static const _maxScale = 8.0;

  /// エリアへ移るときの倍率。
  static const _focusScale = 3.0;

  final _transform = TransformationController();
  Timer? _timer;
  bool _loading = false;
  AreaMapStatus? _status;
  String? _error;

  /// 地図を表示している枠の大きさと、倍率1のときの地図の大きさ。
  Size _viewport = Size.zero;
  Size _mapSize = Size.zero;
  bool _positioned = false;

  /// ピンを置く人のとき：配置の操作中か、と、置くエリア。
  bool _editing = false;
  String? _placing;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
    _timer = Timer.periodic(_interval, (_) {
      if (widget.active) _load();
    });
  }

  @override
  void didUpdateWidget(covariant AreaMapPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _transform.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    _loading = true;
    try {
      final status = await widget.session.areaMap.map(
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() {
        _status = status;
        _error = null;
        if (!status.canEdit) {
          _editing = false;
          _placing = null;
        }
      });
      if (!_positioned) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _showStart());
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('area map error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      _loading = false;
    }
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  AreaMapGroup? _group(String? name) {
    if (name == null) return null;
    for (final g in _status?.groups ?? const <AreaMapGroup>[]) {
      if (g.name == name) return g;
    }
    return null;
  }

  /// はじめの表示：自分のいるエリアのピンがあればそこを中心に、無ければ地図の真ん中。
  void _showStart() {
    if (_positioned || _mapSize == Size.zero || !mounted) return;
    _positioned = true;
    final mine = _group(_status?.myGroup);
    if (mine != null && mine.placed) {
      _center(Offset(mine.x!, mine.y!), 1);
    } else {
      _center(const Offset(0.5, 0.5), 1);
    }
  }

  /// 地図の点（割合）が枠の真ん中に来るように動かす。
  void _center(Offset point, double scale) {
    final s = scale.clamp(_minScale, _maxScale);
    final w = _mapSize.width * s;
    final h = _mapSize.height * s;
    double clampOffset(double value, double content, double view) =>
        content <= view ? (view - content) / 2 : value.clamp(view - content, 0);
    final tx = clampOffset(
      _viewport.width / 2 - point.dx * w,
      w,
      _viewport.width,
    );
    final ty = clampOffset(
      _viewport.height / 2 - point.dy * h,
      h,
      _viewport.height,
    );
    _transform.value = Matrix4.identity()
      ..setEntry(0, 0, s)
      ..setEntry(1, 1, s)
      ..setEntry(0, 3, tx)
      ..setEntry(1, 3, ty);
  }

  /// 地図の全体が枠に収まる倍率（これより小さくはしない）。
  double get _minScale {
    if (_mapSize == Size.zero) return 1;
    return math.min(
      1,
      math.min(
        _viewport.width / _mapSize.width,
        _viewport.height / _mapSize.height,
      ),
    );
  }

  /// エリアへ移る（ピンが無ければ知らせる）。
  void _focus(AreaMapGroup group) {
    if (!group.placed) {
      _notice('「${group.name}」のピンは、まだ地図に置かれていません。');
      return;
    }
    _center(Offset(group.x!, group.y!), _focusScale);
  }

  /// 地図をタップした：配置中なら、選んだエリアのピンをそこへ置く。
  Future<void> _tapMap(Offset local) async {
    final name = _placing;
    if (!_editing || name == null || _saving || _mapSize == Size.zero) return;
    final x = (local.dx / _mapSize.width).clamp(0.0, 1.0);
    final y = (local.dy / _mapSize.height).clamp(0.0, 1.0);
    await _savePoint(name, x, y);
    if (mounted) setState(() => _placing = null);
  }

  Future<void> _savePoint(String name, double? x, double? y) async {
    setState(() => _saving = true);
    try {
      await widget.session.areaMap.setPoint(
        appUserId: widget.session.userId,
        name: name,
        x: x,
        y: y,
      );
      _notice(x == null ? '「$name」のピンを外しました。' : '「$name」のピンを置きました。');
      await _load();
    } catch (e) {
      debugPrint('area map save error: $e');
      _notice(failureText('ピンを保存できませんでした', e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// ピンを押した：そこにいるキャラクターを出す（配置中なら、動かす・外すも選べる）。
  Future<void> _openGroup(AreaMapGroup group) async {
    final action = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => AreaGroupSheet(
        group: group,
        mine: group.name == _status?.myGroup,
        editing: _editing,
        onMove: () => Navigator.of(sheetContext).pop('move'),
        onRemove: () => Navigator.of(sheetContext).pop('remove'),
      ),
    );
    if (!mounted) return;
    if (action == 'move') {
      setState(() => _placing = group.name);
    } else if (action == 'remove') {
      await _savePoint(group.name, null, null);
    }
  }

  /// エリアの一覧（国ごと）。選ぶとそのエリアへ移る。配置中は、選んだエリアを置く対象にする。
  Future<void> _openList() async {
    final status = _status;
    if (status == null) return;
    final chosen = await showModalBottomSheet<AreaMapGroup>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => AreaListSheet(
        status: status,
        editing: _editing,
        onChoose: (g) => Navigator.of(sheetContext).pop(g),
      ),
    );
    if (chosen == null || !mounted) return;
    if (_editing) {
      setState(() => _placing = chosen.name);
      if (chosen.placed) _focus(chosen);
    } else {
      _focus(chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return GardenPage(
      header: PageHeader(
        title: 'エリア情報',
        icon: Icons.map_rounded,
        onMenu: widget.onOpenMenu,
      ),
      body: status == null
          ? Center(
              child: _error == null
                  ? const CircularProgressIndicator()
                  : _MessageCard(message: _error!, onRetry: _load),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_error != null) ...[
                  _MessageCard(message: _error!, onRetry: _load),
                  const SizedBox(height: 8),
                ],
                if (_editing) ...[
                  _EditBanner(
                    placing: _placing,
                    saving: _saving,
                    onChoose: _openList,
                  ),
                  const SizedBox(height: 8),
                ],
                Expanded(child: _mapFrame(status)),
              ],
            ),
      footer: [
        if (status != null)
          _MapFooter(
            people: status.occupied.fold(0, (n, g) => n + g.characters.length),
            onList: _openList,
            onMine: switch (_group(status.myGroup)) {
              final mine? => () => _focus(mine),
              null => null,
            },
            canEdit: status.canEdit,
            editing: _editing,
            onEdit: () => setState(() {
              _editing = !_editing;
              _placing = null;
            }),
          ),
      ],
    );
  }

  Widget _mapFrame(AreaMapStatus status) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: [
          BoxShadow(
            color: AppColors.raspberry.withValues(alpha: 0.2),
            blurRadius: 18,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: LayoutBuilder(
          builder: (context, constraints) {
            _viewport = constraints.biggest;
            // 倍率1は、地図の高さを枠に合わせた大きさ（横に広い地図を、横へスクロールして見る）
            var height = constraints.maxHeight;
            var width = height * worldMapAspect;
            if (width < constraints.maxWidth) {
              width = constraints.maxWidth;
              height = width / worldMapAspect;
            }
            final size = Size(width, height);
            if (size != _mapSize) {
              _mapSize = size;
              WidgetsBinding.instance.addPostFrameCallback((_) => _showStart());
            }
            return ColoredBox(
              color: const Color(0xFF55604E),
              child: InteractiveViewer(
                transformationController: _transform,
                constrained: false,
                minScale: _minScale,
                maxScale: _maxScale,
                boundaryMargin: EdgeInsets.zero,
                child: SizedBox.fromSize(
                  size: size,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _tapMap(d.localPosition),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: Image.asset(
                            worldMapAsset,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.medium,
                          ),
                        ),
                        for (final g in status.groups)
                          if (g.placed &&
                              (_editing ||
                                  g.characters.isNotEmpty ||
                                  g.name == status.myGroup))
                            Positioned(
                              left: g.x! * size.width,
                              top: g.y! * size.height,
                              child: AnimatedBuilder(
                                animation: _transform,
                                builder: (_, child) {
                                  // 拡大しても、ピンは同じ大きさで見えるようにする
                                  final scale = _transform.value
                                      .getMaxScaleOnAxis();
                                  return FractionalTranslation(
                                    translation: const Offset(-0.5, -1),
                                    child: Transform.scale(
                                      scale: 1 / scale,
                                      alignment: Alignment.bottomCenter,
                                      child: child,
                                    ),
                                  );
                                },
                                child: AreaPin(
                                  group: g,
                                  mine: g.name == status.myGroup,
                                  selected: g.name == _placing,
                                  onTap: () => _openGroup(g),
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// 地図のピン。エリアの名前と人数。自分のいるエリアは金色。
class AreaPin extends StatelessWidget {
  const AreaPin({
    super.key,
    required this.group,
    required this.onTap,
    this.mine = false,
    this.selected = false,
  });

  final AreaMapGroup group;
  final VoidCallback onTap;
  final bool mine;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final count = group.characters.length;
    final empty = count == 0;
    final color = mine
        ? const Color(0xFFE0A526)
        : empty
        ? const Color(0xFF9E9599)
        : AppColors.raspberry;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            constraints: const BoxConstraints(maxWidth: 160),
            padding: const EdgeInsets.fromLTRB(8, 4, 8, 4),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: selected ? AppColors.ink : color,
                width: selected ? 2.4 : 1.4,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x55000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    group.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.ink,
                    ),
                  ),
                ),
                if (!empty) ...[
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          Icon(
            mine ? Icons.star_rounded : Icons.location_on_rounded,
            size: 26,
            color: color,
            shadows: const [Shadow(color: Color(0x88000000), blurRadius: 4)],
          ),
        ],
      ),
    );
  }
}

/// ピンを押したときの窓：エリアの名前と、いるキャラクター。
class AreaGroupSheet extends StatelessWidget {
  const AreaGroupSheet({
    super.key,
    required this.group,
    this.mine = false,
    this.editing = false,
    this.onMove,
    this.onRemove,
  });

  final AreaMapGroup group;
  final bool mine;
  final bool editing;
  final VoidCallback? onMove;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: glassCard(radius: 24, opacity: 0.97),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                mine ? Icons.star_rounded : Icons.location_on_rounded,
                color: mine ? const Color(0xFFE0A526) : AppColors.raspberry,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  group.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppColors.ink,
                  ),
                ),
              ),
            ],
          ),
          if (group.country.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 30, top: 2),
              child: Text(
                group.country,
                style: const TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
            ),
          const SizedBox(height: 12),
          if (group.characters.isEmpty)
            const Text(
              'いまは誰もいません。',
              style: TextStyle(fontSize: 13, color: AppColors.inkSoft),
            )
          else
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final c in group.characters) _CharacterChip(name: c),
              ],
            ),
          if (editing) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: onMove,
                    icon: const Icon(Icons.open_with_rounded, size: 18),
                    label: Text(group.placed ? 'ピンを動かす' : 'ピンを置く'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.raspberry,
                    ),
                  ),
                ),
                if (group.placed) ...[
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: onRemove,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.danger,
                    ),
                    child: const Text('外す'),
                  ),
                ],
              ],
            ),
          ],
        ],
      ),
    ),
  );
}

class _CharacterChip extends StatelessWidget {
  const _CharacterChip({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: AppColors.blush.withValues(alpha: 0.6),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.person_rounded, size: 14, color: AppColors.raspberry),
        const SizedBox(width: 3),
        Flexible(
          child: Text(
            name,
            style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
          ),
        ),
      ],
    ),
  );
}

/// エリアの一覧（国ごと）。ふだんは誰かがいるエリアだけ、配置中はすべてのエリアを出す。
class AreaListSheet extends StatefulWidget {
  const AreaListSheet({
    super.key,
    required this.status,
    required this.onChoose,
    this.editing = false,
  });

  final AreaMapStatus status;
  final ValueChanged<AreaMapGroup> onChoose;
  final bool editing;

  @override
  State<AreaListSheet> createState() => _AreaListSheetState();
}

class _AreaListSheetState extends State<AreaListSheet> {
  late bool _all = widget.editing;

  @override
  Widget build(BuildContext context) {
    final status = widget.status;
    final groups = _all ? status.groups : status.occupied;
    final countries = status.byCountry(groups);
    return SafeArea(
      child: Container(
        height: MediaQuery.sizeOf(context).height * 0.75,
        margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        decoration: glassCard(radius: 24, opacity: 0.97),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.format_list_bulleted_rounded,
                  color: AppColors.raspberry,
                  size: 18,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.editing ? 'ピンを置くエリアを選ぶ' : 'エリアと滞在中のキャラクター',
                    style: const TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const Text(
                  '全エリア',
                  style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
                Switch(
                  value: _all,
                  onChanged: (v) => setState(() => _all = v),
                  activeThumbColor: AppColors.raspberry,
                ),
              ],
            ),
            const Divider(color: AppColors.blush),
            Expanded(
              child: countries.isEmpty
                  ? const Center(
                      child: Text(
                        'いまは誰も冒険に出ていません',
                        style: TextStyle(color: AppColors.inkSoft),
                      ),
                    )
                  : ListView(
                      children: [
                        for (final MapEntry(key: country, value: list)
                            in countries.entries) ...[
                          Padding(
                            padding: const EdgeInsets.fromLTRB(4, 10, 4, 4),
                            child: Text(
                              country,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.raspberry,
                              ),
                            ),
                          ),
                          for (final g in list)
                            _AreaListTile(
                              group: g,
                              mine: g.name == status.myGroup,
                              editing: widget.editing,
                              onTap: () => widget.onChoose(g),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AreaListTile extends StatelessWidget {
  const _AreaListTile({
    required this.group,
    required this.mine,
    required this.editing,
    required this.onTap,
  });

  final AreaMapGroup group;
  final bool mine;
  final bool editing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 10, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                mine
                    ? Icons.star_rounded
                    : group.placed
                    ? Icons.location_on_rounded
                    : Icons.location_off_rounded,
                size: 20,
                color: mine
                    ? const Color(0xFFE0A526)
                    : group.placed
                    ? AppColors.raspberry
                    : AppColors.inkSoft,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      group.name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.ink,
                      ),
                    ),
                    if (group.characters.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        group.characters.join('、'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.inkSoft,
                          height: 1.45,
                        ),
                      ),
                    ],
                    if (editing && !group.placed)
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Text(
                          '地図に未配置',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.inkSoft,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (group.characters.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.blush,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${group.characters.length}人',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.ink,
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

/// 配置中の案内。
class _EditBanner extends StatelessWidget {
  const _EditBanner({
    required this.placing,
    required this.saving,
    required this.onChoose,
  });

  final String? placing;
  final bool saving;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 8, 8, 8),
    decoration: glassCard(radius: 18),
    child: Row(
      children: [
        const Icon(
          Icons.push_pin_rounded,
          size: 18,
          color: AppColors.raspberry,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            saving
                ? '保存しています…'
                : placing == null
                ? 'エリアを選ぶか、ピンを押して「動かす」を選んでください。'
                : '「$placing」を置く場所を、地図でタップしてください。',
            style: const TextStyle(fontSize: 12.5, color: AppColors.ink),
          ),
        ),
        TextButton(onPressed: onChoose, child: const Text('エリアを選ぶ')),
      ],
    ),
  );
}

/// 下の欄：一覧・自分の現在地・ピンの配置。
class _MapFooter extends StatelessWidget {
  const _MapFooter({
    required this.people,
    required this.onList,
    required this.onMine,
    required this.canEdit,
    required this.editing,
    required this.onEdit,
  });

  final int people;
  final VoidCallback onList;
  final VoidCallback? onMine;
  final bool canEdit;
  final bool editing;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 6,
    children: [
      _FooterButton(
        icon: Icons.format_list_bulleted_rounded,
        label: '一覧（$people人）',
        onTap: onList,
      ),
      _FooterButton(
        icon: Icons.my_location_rounded,
        label: '現在地',
        onTap: onMine,
      ),
      if (canEdit)
        _FooterButton(
          icon: editing ? Icons.check_rounded : Icons.push_pin_rounded,
          label: editing ? '配置を終える' : 'ピンを配置',
          onTap: onEdit,
          filled: editing,
        ),
    ],
  );
}

class _FooterButton extends StatelessWidget {
  const _FooterButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.filled = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: filled
            ? AppColors.raspberry
            : Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 17,
                  color: filled ? Colors.white : AppColors.raspberry,
                ),
                const SizedBox(width: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: filled ? Colors.white : AppColors.ink,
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

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
    decoration: glassCard(radius: 20),
    child: Row(
      children: [
        const Icon(Icons.cloud_off_rounded, color: AppColors.inkSoft),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            message,
            style: const TextStyle(fontSize: 13, color: AppColors.ink),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('再読み込み')),
      ],
    ),
  );
}
