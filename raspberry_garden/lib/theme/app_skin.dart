import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// アプリの見た目（スキン）。メニューの下の小さなアイコンで切り換える。
enum AppSkin {
  /// 苺色の、もとの見た目。
  raspberry('苺色'),

  /// 黒と灰色の落ち着いた見た目（男性配慮モード）。
  noir('黒');

  const AppSkin(this.label);

  /// メニューの切り換えに出す名前。
  final String label;
}

/// スキンごとの色と背景の絵。
@immutable
class SkinPalette {
  const SkinPalette({
    required this.accent,
    required this.accentLight,
    required this.ink,
    required this.inkSoft,
    required this.blush,
    required this.petal,
    required this.cream,
    required this.wallpaperTint,
    required this.thread,
    required this.gilt,
    required this.danger,
    required this.scrim,
    required this.dialog,
    required this.shadow,
    required this.dialogShadow,
    required this.popupGlow,
    required this.popupTint,
    required this.wallpaper,
    required this.swatch,
    this.monochrome = false,
  });

  /// ボタン・選択中の項目・自分の発言の色。
  final Color accent;
  final Color accentLight;

  /// 文字の色。
  final Color ink;
  final Color inkSoft;

  /// 縁・区切り・淡い面。
  final Color blush;
  final Color petal;
  final Color cream;

  /// 背景に文字を直接載せるときの、背景の絵の上に重ねる色。
  final Color wallpaperTint;
  final Color thread;
  final Color gilt;
  final Color danger;

  /// 窓やメニューの後ろの幕。
  final Color scrim;

  /// 窓の地の色。
  final Color dialog;

  /// カードの影。
  final Color shadow;

  /// 窓（ダイアログ）の影。
  final Color dialogShadow;

  /// ポップアップの窓のまわりの淡い光。
  final Color popupGlow;

  /// ポップアップの窓の地の色。上から順に、下に寄せたとき・浮かせたときの上端、中ほど、下端。
  final List<Color> popupTint;

  /// 画面の背景の絵。
  final String wallpaper;

  /// メニューの切り換えのアイコンの色。
  final Color swatch;

  /// 苺の挿絵などの飾りを、灰色にして出すか。
  final bool monochrome;

  static const raspberry = SkinPalette(
    accent: Color(0xFFE2557F),
    accentLight: Color(0xFFF58FAE),
    ink: Color(0xFF6B3449),
    inkSoft: Color(0xFFB07A8E),
    blush: Color(0xFFFFD6E3),
    petal: Color(0xFFFFEEF6),
    cream: Color(0xFFFFFBFC),
    wallpaperTint: Color(0x77FFFAFD),
    thread: Color(0xFFFFDCEC),
    gilt: Color(0xFFFFAEAA),
    danger: Color(0xFFC0475E),
    scrim: Color(0x50C59ABC),
    dialog: Color(0xEFFFF8FC),
    shadow: Color(0x22F18BB1),
    dialogShadow: Color(0x33F688AE),
    popupGlow: Color(0x45F278A4),
    popupTint: [
      Color(0xEBFFD4E5),
      Color(0xE6FFECF5),
      Color(0xE3FFF1F9),
      Color(0xE0FFFAFE),
    ],
    wallpaper: 'assets/images/main.webp',
    swatch: Color(0xFFF07AA0),
  );

  /// 黒い背景に、明るい灰色の紙面と、鉄色のボタンを載せる。
  static const noir = SkinPalette(
    accent: Color(0xFF3E444C),
    accentLight: Color(0xFF6E7781),
    ink: Color(0xFF26292E),
    inkSoft: Color(0xFF6C727A),
    blush: Color(0xFFD3D6DA),
    petal: Color(0xFFECEEF0),
    cream: Color(0xFFF6F7F8),
    wallpaperTint: Color(0x77EEF0F2),
    thread: Color(0xFFD9DCE0),
    gilt: Color(0xFFB4BAC2),
    danger: Color(0xFFB2473F),
    scrim: Color(0x77101214),
    dialog: Color(0xF2F4F5F7),
    shadow: Color(0x33000000),
    dialogShadow: Color(0x33000000),
    popupGlow: Color(0x456E7781),
    popupTint: [
      Color(0xEBD3D6DA),
      Color(0xE6ECEEF0),
      Color(0xE3ECEEF0),
      Color(0xE0F6F7F8),
    ],
    wallpaper: 'assets/images/skin_noir.webp',
    swatch: Color(0xFF2A2D31),
    monochrome: true,
  );

  static SkinPalette of(AppSkin skin) => switch (skin) {
    AppSkin.raspberry => raspberry,
    AppSkin.noir => noir,
  };
}

/// 今のスキン。変えると、アプリ全体を描き直す（RaspberryGardenApp が聞いている）。
abstract final class AppSkins {
  static const _key = 'app_skin';

  static final ValueNotifier<AppSkin> current = ValueNotifier(
    AppSkin.raspberry,
  );

  /// 今のスキンの色。
  static SkinPalette get palette => SkinPalette.of(current.value);

  /// 保存したスキンを読む（起動時に1度）。読めなければ、もとの見た目のまま。
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getString(_key);
      current.value = AppSkin.values.firstWhere(
        (s) => s.name == saved,
        orElse: () => AppSkin.raspberry,
      );
    } catch (e) {
      debugPrint('skin load error: $e');
    }
  }

  /// スキンを変えて、次に起動したときのために覚えておく。
  static Future<void> select(AppSkin skin) async {
    if (current.value == skin) return;
    current.value = skin;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, skin.name);
    } catch (e) {
      debugPrint('skin save error: $e');
    }
  }
}

/// スキンが変わったら、開いている画面の状態はそのままに、下の全ての部品を描き直す
/// （色は AppColors から描くときに読むので、描き直せば新しい色になる）。
class AppSkinScope extends StatefulWidget {
  const AppSkinScope({super.key, required this.builder});

  /// MaterialApp など（テーマもスキンの色で作り直す）。
  final WidgetBuilder builder;

  @override
  State<AppSkinScope> createState() => _AppSkinScopeState();
}

class _AppSkinScopeState extends State<AppSkinScope> {
  @override
  void initState() {
    super.initState();
    AppSkins.current.addListener(_reskin);
  }

  @override
  void dispose() {
    AppSkins.current.removeListener(_reskin);
    super.dispose();
  }

  void _reskin() {
    if (!mounted) return;
    setState(() {});
    void rebuild(Element element) {
      element.markNeedsBuild();
      element.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
