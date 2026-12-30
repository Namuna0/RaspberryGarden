import 'package:flutter/material.dart';

import 'app_skin.dart';

export 'app_skin.dart';

/// いちご色の操作部と、白に桜色を重ねた背景・カード。
abstract final class AppColors {
  // 色は今のスキン（AppSkins）から読む。スキンを変えるとアプリ全体を描き直すので、const にはしない。
  static SkinPalette get _p => AppSkins.palette;

  // 初期のボタンと同じ配色。選択中の項目と自分の発言にも使う。
  static Color get raspberry => _p.accent;
  static Color get raspberryLight => _p.accentLight;
  static const onAccent = Colors.white;
  static LinearGradient get gradient => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [raspberryLight, raspberry],
  );

  static Color get ink => _p.ink;
  static Color get inkSoft => _p.inkSoft;
  static Color get blush => _p.blush;
  static Color get petal => _p.petal;
  static Color get cream => _p.cream;
  static const descriptionOpacity = 0.70;
  static Color get wallpaperTint => _p.wallpaperTint;
  static Color get thread => _p.thread;
  static Color get gilt => _p.gilt;
  static Color get danger => _p.danger;
  static Color get scrim => _p.scrim;

  /// 窓の地の色と、カードの影。
  static Color get dialog => _p.dialog;
  static Color get shadow => _p.shadow;

  /// 画面の背景の絵。
  static String get wallpaper => _p.wallpaper;
}

abstract final class AppTheme {
  static const fontFamily = 'ZenMaruGothic';

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.raspberry,
      primary: AppColors.raspberry,
      surface: AppColors.cream,
      onSurface: AppColors.ink,
      onSurfaceVariant: AppColors.inkSoft,
      onPrimary: AppColors.onAccent,
      error: AppColors.danger,
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: Colors.transparent,
      // ボタンの高さと余白を、どの端末でも同じにする（既定では、パソコンだけ詰まって文字が縁に付く）
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      // マウスを重ねたとき・押したときの色（既定の灰色は、押せないように見える）
      hoverColor: AppColors.blush.withValues(alpha: 0.35),
      highlightColor: AppColors.blush.withValues(alpha: 0.4),
      splashColor: AppColors.blush.withValues(alpha: 0.5),
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
        fontFamily: fontFamily,
      ),
      dividerTheme: DividerThemeData(color: AppColors.blush, thickness: 1),
      bottomSheetTheme: BottomSheetThemeData(modalBarrierColor: AppColors.scrim),
      dialogTheme: DialogThemeData(
        backgroundColor: AppColors.dialog,
        surfaceTintColor: Colors.transparent,
        barrierColor: AppColors.scrim,
        shadowColor: AppSkins.palette.dialogShadow,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: const TextStyle(fontFamily: fontFamily, color: Colors.white, fontSize: 13),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: AppColors.raspberry,
        selectionColor: AppColors.blush,
        selectionHandleColor: AppColors.raspberry,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: AppColors.raspberry),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.ink.withValues(alpha: 0.92),
        contentTextStyle: const TextStyle(fontFamily: fontFamily, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

/// 透明なカードと通常の紙面で、縁と影の強さをそろえる。
BoxDecoration glassCard({double radius = 20, double opacity = 0.82, Color? color}) {
  return BoxDecoration(
    // 色の指定が無ければ、スキンの紙面の色（苺色は白）。
    color: (color ?? AppSkins.palette.card).withValues(alpha: opacity),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: const Color(0xF2FFFFFF)),
    boxShadow: [BoxShadow(color: AppColors.shadow, blurRadius: 14, offset: const Offset(0, 3))],
  );
}

/// ルールと同じ紙面。本文・案内・検索結果に使い、文字は透過させない。
BoxDecoration descriptionCard({double radius = 20, double opacity = AppColors.descriptionOpacity}) =>
    glassCard(radius: radius, color: AppColors.cream, opacity: opacity);

/// 白い丸ボタンと入力欄。本文のカードとは別に、初期の縁幅と苺色の影を使う。
BoxDecoration glassButton({required double radius, double opacity = 0.86}) {
  return BoxDecoration(
    color: AppColors.cream.withValues(alpha: opacity),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: Colors.white, width: 1.5),
    boxShadow: [
      BoxShadow(
        color: AppColors.raspberry.withValues(alpha: 0.14),
        blurRadius: 16,
        offset: const Offset(0, 4),
      ),
    ],
  );
}
