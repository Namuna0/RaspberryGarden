import '../models/adventure_status.dart';
import '../models/battle_status.dart';
import 'adventure_api.dart';

/// 今宣言できること（[choices]）を、今いるエリア（[area]）の施設と合わせて、画面に並べる形にしたもの。
/// 画面は数秒ごとの読み直しやボタンのたびに描き直すので、どちらも替わらないあいだ（[isFor]）は、作ったものを使い続ける。
class AdventureMenu {
  AdventureMenu(this.choices, this.area);

  final AdventureChoices choices;
  final AdventureArea area;

  /// [choices] と [area] から作ったものか（同じなら、作り直さなくてよい）。
  bool isFor(AdventureChoices choices, AdventureArea area) =>
      identical(this.choices, choices) && identical(this.area, area);

  /// 宣言できることを、施設の手段を探す形にしたもの。value も名前（宣言するときに送る）。
  late final List<BattleChoice> labels = [
    for (final c in choices.choices)
      BattleChoice(value: c.label, label: c.label),
  ];

  late final List<String> _facilityNames = [
    for (final f in area.facilities) f.name,
  ];

  /// 施設の行動に当たる、宣言できる手段。
  List<AdventureChoice> offered(String facility, String action) =>
      _matching(labels, facility, action);

  /// 施設の行動に当たる、今は宣言できない手段（value は宣言の名前）。
  List<AdventureChoice> waiting(String facility, String action) => _matching(
    [
      for (final label in choices.unavailable.keys)
        BattleChoice(value: label, label: label),
    ],
    facility,
    action,
  );

  /// 施設の行動を、今は宣言できない理由。無ければ null。
  String? waitingReason(String facility, String action) =>
      unavailableReasonForFacility(
        choices.unavailable,
        facility: facility,
        action: action,
        area: area.name,
        facilities: _facilityNames,
      );

  List<AdventureChoice> _matching(
    List<BattleChoice> from,
    String facility,
    String action,
  ) => choicesForFacility(
    from,
    facility: facility,
    action: action,
    area: area.name,
    facilities: _facilityNames,
  );

  /// 持っている食べ物で受ける食事のセット効果（施設の食事のものは、その施設のボタンから宣言する）。
  late final List<FoodSet> ownFoodSets = [
    for (final s in choices.foodSets)
      if (s.facility.isEmpty) s,
  ];

  /// まだ報酬を受け取れない受注中のクエスト。
  late final List<BlockedQuest> waitingQuests = blockedQuests(
    choices.unavailable,
  );

  /// 進行ロールを今は振れない理由（振れる・進行ロールが無いなら空）。
  late final String progressBlocked = progressBlockedReason(
    labels,
    choices.unavailable,
  );

  /// 宣言できることの枠に出すもの（種類ごと）。製作はレシピ書ごとにまとめ、もとの行動（《調理》など）は出さない。
  late final List<AdventureChoiceGroup> groups = _groups();

  List<AdventureChoiceGroup> _groups() {
    final all = choices.choices;
    final recipes = [
      for (final c in all)
        if (c.kind == 'recipe' && c.books.isNotEmpty) c,
    ];
    final crafting = {for (final r in recipes) r.label};
    final bookCount = <String, int>{};
    for (final r in recipes) {
      for (final b in r.books) {
        bookCount[b] = (bookCount[b] ?? 0) + 1;
      }
    }
    return [
      ...groupAdventureChoices(
        [
          for (final c in _others())
            if (!crafting.contains(c.value)) c,
        ],
        items: {
          for (final c in all)
            if (c.kind == 'item') c.label,
        },
      ),
      if (recipes.isNotEmpty)
        AdventureChoiceGroup(
          kind: AdventureChoiceKind.recipe,
          title: 'レシピ',
          choices: [
            for (final r in recipes)
              for (final b in r.books)
                AdventureChoice(
                  value: recipeBookValue(r.label, b),
                  // 同じレシピ書を別の行動でも使えるときは、行動の名前を添える
                  title: bookCount[b]! > 1 && r.label != b
                      ? '《$b》（${r.label}）'
                      : '《$b》',
                ),
          ],
        ),
    ];
  }

  /// 施設のボタンで扱わない、宣言できること（自分のスキルと、施設に当たらないエリアの行動）。
  List<BattleChoice> _others() {
    final covered = <String>{
      for (final f in [...area.facilities, ...area.commonShop])
        for (final action in f.actions)
          if (f.declares(action))
            for (final c in offered(f.name, action)) c.value,
    };
    return [
      for (final (i, c) in choices.choices.indexed)
        // 移動は、施設の行き先から宣言する
        // 食事セット効果は、「セット効果」の入口から宣言する
        // クエストの放棄は、活動の画面から行う
        if (!covered.contains(c.label) &&
            c.kind != 'mealSet' &&
            c.service != 'questAbandon' &&
            !(c.area && c.label.startsWith('移動・')))
          labels[i],
    ];
  }
}
