import 'package:flutter/material.dart';

import '../models/area_map.dart';
import '../pages/area_map_page.dart' show worldMapAsset, worldMapAspect;
import '../theme/app_theme.dart';

/// 行き先を選ぶときの小さな世界地図。今いるところ（金色）と、行き先（苺色・名前付き）のピンを出す。
/// 指で広げて拡大できる。行き先のピンを押すと [onTapArea] にそのエリアの名前を渡す。
/// 地図はとても広いので、はじめから [initialScale] 倍に拡大して今いるところ（無ければ行き先）を真ん中に出す。
/// ピンと名前は、拡大しても同じ大きさのまま（拡大でつぶれないように）。
class AreaMiniMap extends StatefulWidget {
  const AreaMiniMap({
    super.key,
    required this.status,
    required this.areas,
    this.onTapArea,
  });

  final AreaMapStatus status;

  /// 行き先のエリアの名前。
  final List<String> areas;
  final ValueChanged<String>? onTapArea;

  /// はじめの拡大率（以前の最大の拡大 5倍の、さらに2倍）。
  static const double initialScale = 10;

  /// 最大の拡大率。
  static const double maxScale = 20;

  /// 地図に置ける行き先（まとまりのピンの位置が決まっているもの）。同じピンの行き先はまとめる。
  Map<AreaMapGroup, List<String>> get _destinations {
    final result = <AreaMapGroup, List<String>>{};
    for (final area in areas) {
      final group = status.group(status.areaGroups[area] ?? area);
      if (group != null && group.placed) {
        result.putIfAbsent(group, () => []).add(area);
      }
    }
    return result;
  }

  /// 地図に出すものがあるか（今いるところか、行き先のどれかのピンの位置が決まっている）。
  bool get hasPins =>
      _destinations.isNotEmpty || status.group(status.myGroup)?.placed == true;

  @override
  State<AreaMiniMap> createState() => _AreaMiniMapState();
}

class _AreaMiniMapState extends State<AreaMiniMap> {
  final _transform = TransformationController();

  /// はじめの拡大を決めた地図の大きさ（大きさが変わったら決め直す）。
  Size? _placedFor;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  /// はじめに真ん中に出す場所（地図の幅・高さに対する割合）。今いるところ、無ければ最初の行き先。
  Offset? get _focus {
    final here = widget.status.group(widget.status.myGroup);
    if (here != null && here.placed) return Offset(here.x!, here.y!);
    final first = widget._destinations.keys.firstOrNull;
    return first == null ? null : Offset(first.x!, first.y!);
  }

  /// [size] の地図を [AreaMiniMap.initialScale] 倍にして、[_focus] を真ん中に出す（地図の外は見せない）。
  void _placeInitial(Size size) {
    if (_placedFor == size) return;
    _placedFor = size;
    const scale = AreaMiniMap.initialScale;
    final focus = _focus ?? const Offset(0.5, 0.5);
    double shift(double extent, double at) =>
        (extent / 2 - scale * at * extent).clamp(extent - scale * extent, 0.0);
    _transform.value = Matrix4.identity()
      ..translateByDouble(
        shift(size.width, focus.dx),
        shift(size.height, focus.dy),
        0,
        1,
      )
      ..scaleByDouble(scale, scale, 1, 1);
  }

  @override
  Widget build(BuildContext context) {
    final destinations = widget._destinations;
    final here = widget.status.group(widget.status.myGroup);
    final onTapArea = widget.onTapArea;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(
        aspectRatio: worldMapAspect,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            _placeInitial(size);
            return InteractiveViewer(
              transformationController: _transform,
              maxScale: AreaMiniMap.maxScale,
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
                  if (here != null && here.placed)
                    _pin(size, here, '現在地', const Color(0xFFE0A526), null),
                  for (final e in destinations.entries)
                    if (e.key != here)
                      _pin(
                        size,
                        e.key,
                        e.value.join('・'),
                        AppColors.raspberry,
                        onTapArea == null
                            ? null
                            : () => onTapArea(e.value.first),
                      ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _pin(
    Size size,
    AreaMapGroup group,
    String label,
    Color color,
    VoidCallback? onTap,
  ) => Positioned(
    left: group.x! * size.width,
    top: group.y! * size.height,
    child: FractionalTranslation(
      translation: const Offset(-0.5, -1),
      // 拡大しても、ピンと名前は同じ大きさのまま（ピンの先を地図の場所に合わせたまま縮める）
      child: ValueListenableBuilder<Matrix4>(
        valueListenable: _transform,
        builder: (context, matrix, child) => Transform.scale(
          scale: 1 / matrix.getMaxScaleOnAxis(),
          alignment: Alignment.bottomCenter,
          child: child,
        ),
        child: GestureDetector(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: color, width: 1.2),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.bold,
                    color: AppColors.ink,
                  ),
                ),
              ),
              Icon(Icons.location_on_rounded, size: 18, color: color),
            ],
          ),
        ),
      ),
    ),
  );
}
