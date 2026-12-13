import 'package:flutter/widgets.dart';

/// アプリが前に出ているか（画面の読み直しを続けてよいか）。
/// inactive（通知を引き下ろした・デスクトップで窓の選択が外れたなど）は、まだ見えているので前に出ている扱い。
/// hidden・paused（裏に回った・最小化した）と detached は裏の扱い。まだ分からない（null）ときは前の扱い。
bool appInForeground(AppLifecycleState? state) => switch (state) {
  null || AppLifecycleState.resumed || AppLifecycleState.inactive => true,
  AppLifecycleState.hidden ||
  AppLifecycleState.paused ||
  AppLifecycleState.detached => false,
};
