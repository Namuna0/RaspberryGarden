import 'package:flutter/material.dart';

/// メニューに並ぶ画面。並びはメニューの上から下の順。
enum AppSection {
  home('ホーム', Icons.home_rounded),
  chat('チャット', Icons.chat_bubble_rounded),
  search('データ検索', Icons.auto_stories_rounded),
  status('ステータス', Icons.person_rounded),
  activity('活動', Icons.event_note_rounded),
  inventory('所有品', Icons.inventory_2_rounded),
  equipment('装備', Icons.checkroom_rounded),
  achievement('アチーブメント', Icons.emoji_events_rounded),
  farmRecord('農地記録', Icons.grass_rounded),
  housingRecord('ハウジング記録', Icons.house_rounded),
  creation('キャラクター作成', Icons.person_add_alt_1_rounded),
  adventure('冒険', Icons.explore_rounded),
  farm('農地', Icons.agriculture_rounded),
  battle('バトル', Icons.shield_rounded),
  areaMap('エリア情報', Icons.map_rounded),
  rules('ルール', Icons.menu_book_rounded),
  admin('管理者', Icons.admin_panel_settings_rounded);

  const AppSection(this.label, this.icon);

  /// メニューと見出しに出す名前。
  final String label;
  final IconData icon;
}
