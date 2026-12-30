import '../api/api_client.dart';
import '../session/app_session.dart';
import '../widgets/character/character_action_sheets.dart';
import 'app_section.dart';

/// [section] のページが開いたときに読むものを、先に読み始める（切り替えの絵を重ねているあいだに進める）。
/// 返事はそのページが使う（[ApiClient.prepare]）。順に読むもの（冒険の宣言できることなど）も、ここでは同時に頼む。
/// ページの読むものを変えたら、ここも合わせる（合っていなくても、ページが自分で読むので動く）。
/// [first] は、そのページを初めて開くとき（一度だけ読むページのもの）。
void prepareSection(
  AppSession session,
  AppSection section, {
  required bool first,
}) {
  final me = session.userId;
  final character = session.character;
  void text(String path) => character.text(path: path, me: me);
  session.api.prepare(() {
    switch (section) {
      case AppSection.home:
        character.current(me: me);
        text('/api/character/status');
        text('/api/character/resources');
        text(inventoryPath);
        text('/api/character/appstate');
        session.adventure.status(me: me);
        character.spiritStones(me: me);
      case AppSection.adventure:
        session.adventure.status(me: me);
        session.adventure.choices(me: me);
      case AppSection.activity:
        character.current(me: me);
        text('/api/character/appstate');
        character.acceptedQuests(me: me);
      case AppSection.farm:
        session.farm.status();
        session.farm.mine(me: me);
      case AppSection.battle:
        session.battle.status(me: me);
      case AppSection.areaMap:
        session.areaMap.map(me: me);
      case AppSection.playerRecord:
        session.player.record(me: me);
      case AppSection.skillLearning:
        character.learnableSkills(me: me);
      case AppSection.status:
        text('/api/character/status');
        // 顔アイコン
        character.current(me: me);
      case AppSection.inventory:
        text(inventoryPath);
      case AppSection.equipment:
        text(equipmentPath);
      case AppSection.farmRecord:
        character.farmRecords(me: me);
      case AppSection.achievement:
        session.achievement.list(me: me);
      case AppSection.creation when first:
        session.creation.data();
      // 開いたときに読むものが無いか、開いてから決まるページ
      case AppSection.creation ||
          AppSection.chat ||
          AppSection.search ||
          AppSection.housingRecord ||
          AppSection.rules ||
          AppSection.admin:
    }
  });
}
