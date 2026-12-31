import 'package:flutter/material.dart';

import '../../models/battle_status.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../character/character_icon.dart';

/// エネミーのアイコンの置き場所（「エネミー名.webp」）。
const enemyImageBase =
    'https://pub-4017f1c1663145c19038f1fb2b0f1c26.r2.dev/enemy/';

/// エネミーのアイコンの URL（試す順）。同じエネミーが複数いると、Bot は名前の後ろに
/// 「A」「B」…（27体目からは番号）を付けるので、その名前の絵が無ければ、付けた文字を除いた名前の絵を使う。
List<String> enemyIconUrls(String name) {
  final full = name.trim();
  if (full.isEmpty) return const [];
  final base = full.replaceFirst(RegExp(r'(?:[A-Z]|[0-9]+)$'), '');
  return [
    for (final n in {full, base})
      if (n.isNotEmpty) '$enemyImageBase${Uri.encodeComponent(n)}.webp',
  ];
}

/// 戦闘に出ている1体の顔の絵（丸く切り抜くのは、置く側）。読めなければ名前の頭文字を出す。
class BattleActorFace extends StatelessWidget {
  const BattleActorFace({super.key, required this.actor, this.fontSize = 21});

  final BattleActor actor;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final initial = Center(
      child: Text(
        initialOf(actor.name),
        style: TextStyle(
          color: AppColors.onAccent,
          fontSize: fontSize,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
    final iconUrls = !actor.isAlly
        ? enemyIconUrls(actor.name)
        : [
            if (actor.iconUrl?.trim() case final url? when url.isNotEmpty) url,
            // プレイヤーのアイコンが決まっていない・読めないときは、決まった絵
            if (!actor.isNpc) defaultCharacterIconUrl,
          ];
    // 後ろの候補から順に、読めなかったときの代わりにする（どれも読めなければ頭文字の丸）
    Widget icon = initial;
    for (final url in iconUrls.reversed) {
      final otherwise = icon;
      icon = Image.network(
        url,
        key: ValueKey(url),
        fit: BoxFit.cover,
        // Web 版：外部の画像が読み込みを許可していなくても、<img> で出す
        webHtmlElementStrategy: WebHtmlElementStrategy.fallback,
        // 読み込むまでは頭文字の丸を出しておく
        frameBuilder: (context, child, frame, synchronous) =>
            frame == null && !synchronous ? initial : child,
        errorBuilder: (context, error, stackTrace) => otherwise,
      );
    }
    return icon;
  }
}
