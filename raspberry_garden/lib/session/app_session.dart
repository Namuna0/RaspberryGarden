import '../api/achievement_api.dart';
import '../api/adventure_api.dart';
import '../api/api_client.dart';
import '../api/area_map_api.dart';
import '../api/battle_api.dart';
import '../api/character_api.dart';
import '../api/character_creation_api.dart';
import '../api/chat_api.dart';
import '../api/database_api.dart';
import '../api/farm_api.dart';
import '../api/player_api.dart';

/// アプリ全体で共有する接続先と利用者（この端末の ID）。起動時に一度だけ作る。
class AppSession {
  AppSession({required this.api, required this.userId})
    : chat = ChatApi(api),
      database = DatabaseApi(api),
      battle = BattleApi(api),
      character = CharacterApi(api),
      adventure = AdventureApi(api),
      areaMap = AreaMapApi(api),
      farm = FarmApi(api),
      achievement = AchievementApi(api),
      player = PlayerApi(api),
      creation = CharacterCreationApi(api);

  final ApiClient api;

  /// この端末の利用者 ID（アプリから送った発言の印になる）。
  final String userId;

  /// 重症ロールの結果の窓で、閉じたところまでの出来事の番号。
  /// バトルと冒険のどちらの画面で閉じても、もう一度は出さない。
  int closedInjurySeq = 0;

  final ChatApi chat;
  final DatabaseApi database;
  final BattleApi battle;
  final CharacterApi character;
  final AdventureApi adventure;
  final AreaMapApi areaMap;
  final FarmApi farm;
  final AchievementApi achievement;
  final PlayerApi player;
  final CharacterCreationApi creation;
}
