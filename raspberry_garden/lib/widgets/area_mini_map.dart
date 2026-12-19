import 'package:flutter/material.dart';

import '../models/area_map.dart';
import '../pages/area_map_page.dart' show worldMapAsset, worldMapAspect;
import '../theme/app_theme.dart';

/// 行き先を選ぶときの小さな世界地図。今いるところ（金色）と、行き先（苺色・名前付き）のピンを出す。
/// 指で広げて拡大できる。行き先のピンを押すと [onTapArea] にそのエリアの名前を渡す。
class AreaMiniMap extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final destinations = _destinations;
    final here = status.group(status.myGroup);
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: AspectRatio(
        aspectRatio: worldMapAspect,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            return InteractiveViewer(
              maxScale: 5,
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
                            : () => onTapArea!(e.value.first),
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
  );
}
