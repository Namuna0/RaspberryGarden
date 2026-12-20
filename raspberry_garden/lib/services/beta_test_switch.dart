import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// βテストスイッチ。ステータスの画面で切り換え、この端末に覚えておく。
///
/// ON：ステータス・所有品・装備の画面で、今までどおり値を自由に編集できる（テスト用）。
/// OFF：宣言の処理が記録する値は手で変えない。ステータスの基本・成長・習得称号・習得クラス・習得特性・
/// 習得スキル・ディスティニースパイクは押せず、所有品は足せない（減らす・削除と、ページの切り替えだけできる）。
abstract final class BetaTestSwitch {
  static const _key = 'beta_test_switch';

  /// 今の状態。初めは ON（今までどおり）。
  static final ValueNotifier<bool> enabled = ValueNotifier(true);

  /// 保存した状態を読む（起動時に1度）。読めなければ ON のまま。
  static Future<void> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled.value = prefs.getBool(_key) ?? true;
    } catch (e) {
      debugPrint('beta switch load error: $e');
    }
  }

  /// 切り換えて、次に起動したときのために覚えておく。
  static Future<void> set(bool on) async {
    if (enabled.value == on) return;
    enabled.value = on;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, on);
    } catch (e) {
      debugPrint('beta switch save error: $e');
    }
  }
}
