import 'package:flutter/material.dart';

/// いちご色の操作部と、白に桜色を重ねた背景・カード。
abstract final class AppColors {
  // 初期のボタンと同じ配色。選択中の項目と自分の発言にも使う。
  static const raspberry = Color(0xFFE2557F);
  static const raspberryLight = Color(0xFFF58FAE);
  static const onAccent = Colors.white;
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [raspberryLight, raspberry],
  );

  static const ink = Color(0xFFC26588);
  static const inkSoft = Color(0xFFD78CAB);
  static const blush = Color(0xFFFFD6E3);
  static const petal = Color(0xFFFFEEF6);
  static const cream = Color(0xFFFFFBFD);
  static const thread = Color(0xFFFFDCEC);
  static const gilt = Color(0xFFFFAEAA);
  static const danger = Color(0xFFE45270);
  static const scrim = Color(0x50C59ABC);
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
      textTheme: ThemeData.light().textTheme.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
        fontFamily: fontFamily,
      ),
      dividerTheme: const DividerThemeData(color: AppColors.blush, thickness: 1),
      bottomSheetTheme: const BottomSheetThemeData(modalBarrierColor: AppColors.scrim),
      dialogTheme: const DialogThemeData(
        backgroundColor: Color(0xEFFFF8FC),
        surfaceTintColor: Colors.transparent,
        barrierColor: AppColors.scrim,
        shadowColor: Color(0x33F688AE),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          gradient: AppColors.gradient,
          borderRadius: BorderRadius.circular(12),
        ),
        textStyle: const TextStyle(fontFamily: fontFamily, color: Colors.white, fontSize: 13),
      ),
      textSelectionTheme: const TextSelectionThemeData(
        cursorColor: AppColors.raspberry,
        selectionColor: AppColors.blush,
        selectionHandleColor: AppColors.raspberry,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: AppColors.raspberry),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: AppColors.raspberry.withValues(alpha: 0.94),
        contentTextStyle: const TextStyle(fontFamily: fontFamily, color: Colors.white),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
    );
  }
}

/// 透明なカードと通常の紙面で、縁と影の強さをそろえる。
BoxDecoration glassCard({double radius = 20, double opacity = 0.90}) {
  return BoxDecoration(
    color: Colors.white.withValues(alpha: opacity),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: const Color(0xF2FFFFFF)),
    boxShadow: const [BoxShadow(color: Color(0x22F18BB1), blurRadius: 14, offset: Offset(0, 3))],
  );
}
