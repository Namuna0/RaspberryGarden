import 'package:flutter/material.dart';

/// 数字を表示用に整える。整数はそのまま、小数は1桁まで。
String formatNumber(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// 時刻を端末の時刻で「HH:mm」にする。
String formatClock(DateTime time) {
  final local = time.toLocal();
  return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
}

/// 名前の先頭の1文字（丸いアイコンの代わりに使う）。空なら「?」。
String initialOf(String name) {
  // 「【Raspberry Garden】ゾルファ」のような、頭の【…】の印は飛ばして名前の頭文字にする
  final trimmed = name.trim().replaceFirst(RegExp(r'^【[^】]*】\s*(?=\S)'), '');
  return trimmed.isEmpty ? '?' : trimmed.characters.first;
}
