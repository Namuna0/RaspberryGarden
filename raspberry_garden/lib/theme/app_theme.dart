import 'package:flutter/material.dart';

/// ラズベリーガーデンの色と形。背景のパステルピンクに合わせた、白い半透明のカードと苺色のアクセント。
abstract final class AppColors {
  /// 苺色（ボタン・見出し・自分の吹き出し）。
  static const raspberry = Color(0xFFE2557F);

  /// 少し明るい苺色（グラデーションの明るい側）。
  static const raspberryLight = Color(0xFFF58FAE);

  /// 濃いローズ（本文の文字色）。
  static const ink = Color(0xFF6B3449);

  /// 薄いローズ（時刻・補足の文字色）。
  static const inkSoft = Color(0xFFB07A8E);

  /// 淡いピンク（チップ・枠線）。
  static const blush = Color(0xFFFFD6E3);

  /// カードの白（少し桃色がかった白）。
  static const cream = Color(0xFFFFFBFC);

  /// 戻せない操作の印（戦闘を閉じるなど）。苺色より暗い赤。
  static const danger = Color(0xFFC0475E);

  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [raspberryLight, raspberry],
  );
}

abstract final class AppTheme {
  static const fontFamily = 'ZenMaruGothic';

  static ThemeData get light {
    final scheme = ColorScheme.fromSeed(
      seedColor: AppColors.raspberry,
      primary: AppColors.raspberry,
      surface: AppColors.cream,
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

/// 白い半透明のカード（背景の模様がうっすら透ける）。
BoxDecoration glassCard({double radius = 20, double opacity = 0.86}) {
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
