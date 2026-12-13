import 'package:flutter/material.dart';

/// 背景の木苺と同じ桜色を重ね、文字と記号は彩度を抑えたローズで描く。
abstract final class AppColors {
  static const ink = Color(0xFF614653);
  static const inkSoft = Color(0xFF866575);
  static const raspberry = Color(0xFFA85273);
  static const raspberryLight = Color(0xFFE5A0BA);
  static const blush = Color(0xFFF6DCE6);
  static const petal = Color(0xFFFCEDF4);
  static const cream = Color(0xFFFFFBFD);
  static const thread = Color(0xFFF0D2DF);
  static const gilt = Color(0xFFC19C8B);
  static const danger = Color(0xFFB44463);
  static const scrim = Color(0x42644A5C);

  /// 操作部と選択状態。文字とアイコンは onAccent を組み合わせる。
  static const onAccent = Color(0xFF783B57);
  static const gradient = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFBE0EB), Color(0xFFF3C1D5)],
  );

  /// 広い面は白を多くし、背景の花と同じ淡さに寄せる。
  static const wash = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFFEEEF5), Color(0xFFFADAE8)],
  );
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
      onPrimary: Colors.white,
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
        backgroundColor: Color(0xEAFFFAFD),
        surfaceTintColor: Colors.transparent,
        barrierColor: AppColors.scrim,
        shadowColor: Color(0x3377445C),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(12)),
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
        backgroundColor: AppColors.ink.withValues(alpha: 0.92),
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
    boxShadow: const [BoxShadow(color: Color(0x15895B74), blurRadius: 12, offset: Offset(0, 3))],
  );
}
