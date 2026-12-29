import 'package:flutter/material.dart';

/// メニューに並ぶ画面。並びはメニューの上から下の順。
/// キャラクター記録の仲間（[statusGroup]）は、メニューにはキャラクター記録だけを出し、その画面の中で選ぶ。
/// スキル習得は、キャラクター記録のステータスから開く。
enum AppSection {
  home('ホーム', Icons.home_rounded),
  chat('チャット', Icons.chat_bubble_rounded),
  search('データ検索', Icons.auto_stories_rounded),
  playerRecord('プレイヤー記録', Icons.history_edu_rounded),
  status('キャラクター記録', Icons.person_rounded),
  inventory('所有品', Icons.inventory_2_rounded),
  equipment('装備', Icons.checkroom_rounded),
  farmRecord('農地記録', Icons.eco_rounded),
  housingRecord('ハウジング記録', Icons.house_rounded),
  achievement('アチーブメント', Icons.emoji_events_rounded),
  skillLearning('スキル習得', Icons.auto_fix_high_rounded),
  creation('キャラクター作成', Icons.person_add_alt_1_rounded),
  adventure('冒険', Icons.explore_rounded),
  farm('農地', Icons.grass_rounded),
  activity('活動', Icons.event_note_rounded),
  battle('バトル', Icons.shield_rounded),
  areaMap('エリア情報', Icons.map_rounded),
  rules('ルール', Icons.menu_book_rounded),
  admin('管理者', Icons.admin_panel_settings_rounded);

  const AppSection(this.label, this.icon);

  /// メニューと見出しに出す名前。
  final String label;

  /// キャラクター記録の画面の中の切り替えに出す名前（キャラクター記録そのものは「ステータス」）。
  String get tabLabel => this == status ? 'ステータス' : label;
  final IconData icon;

  /// キャラクター記録の画面の中で選ぶ画面（同じ画面として扱う）。並びは切り替えの順。
  static const statusGroup = [
    status,
    inventory,
    equipment,
    farmRecord,
    housingRecord,
    achievement,
  ];

  /// メニューに出す画面（キャラクター記録の中で開く画面は、キャラクター記録だけ）。
  static List<AppSection> get menu => [
    for (final s in values)
      if (s.menuSection == s) s,
  ];

  /// メニューで選ばれて見える画面（キャラクター記録の中で開く画面は、キャラクター記録）。
  AppSection get menuSection =>
      statusGroup.contains(this) || this == skillLearning ? status : this;
}
