import 'package:flutter/material.dart';

/// ラズベリーガーデンの色と形。背景のパステルピンクに合わせた、白い半透明のカードと苺色のアクセント。
abstract final class AppColors {
  /// 苺色（ボタン・見出し・自分の吹き出し）。
  static const raspberry = Color(0xFFB42D5B);

  /// 明るい苺色（装飾・区切り線）。
  static const raspberryLight = Color(0xFFE17891);

  /// 濃いローズ（本文の文字色）。
  static const ink = Color(0xFF572F40);

  /// 薄いローズ（時刻・補足の文字色）。
  static const inkSoft = Color(0xFF855469);

  /// 淡いピンク（チップ・枠線）。
  static const blush = Color(0xFFF7D1D9);

  /// カードの白（少し桃色がかった白）。
  static const cream = Color(0xFFFFFCF9);

  /// 戻せない操作の印（戦闘を閉じるなど）。苺色より暗い赤。
  static const danger = Color(0xFFAD293C);

  /// 花びらと、飾り枠の淡い金色。
  static const petal = Color(0xFFFFEEF1);
  static const gilt = Color(0xFFC58D59);
  static const thread = Color(0xFFE9B8B3);

  // 白文字の操作部。明るい端でも文字の濃淡が保てる色を使う。
  static const gradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFFC83B6C), raspberry, Color(0xFFAC2B53)],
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

/// 乳白色の紙面。ごく薄い縁取りと影で背景の線画から分ける。
BoxDecoration glassCard({double radius = 20, double opacity = 0.90}) {
  return BoxDecoration(
    gradient: LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [
        Colors.white.withValues(alpha: opacity),
        AppColors.cream.withValues(alpha: opacity),
      ],
    ),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(color: const Color(0xFFF0C6CE), width: 1),
    boxShadow: const [
      BoxShadow(color: Color(0x12A3556C), blurRadius: 12, offset: Offset(0, 4)),
      BoxShadow(color: Color(0x12A3556C), offset: Offset(0, 1.5)),
    ],
  );
}
