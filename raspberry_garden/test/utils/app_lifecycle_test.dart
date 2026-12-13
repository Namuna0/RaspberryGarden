import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:raspberry_garden/utils/app_lifecycle.dart';

void main() {
  test('見えている間は前、裏に回ったら裏として扱う', () {
    expect(appInForeground(null), isTrue);
    expect(appInForeground(AppLifecycleState.resumed), isTrue);
    // 通知を引き下ろした・デスクトップで窓の選択が外れたときは、まだ見えている
    expect(appInForeground(AppLifecycleState.inactive), isTrue);
    expect(appInForeground(AppLifecycleState.hidden), isFalse);
    expect(appInForeground(AppLifecycleState.paused), isFalse);
    expect(appInForeground(AppLifecycleState.detached), isFalse);
  });
}
