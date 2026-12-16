import 'adventure_api.dart';

/// バトルの宣言（/api/battle/declare）。スキル・対象・消費・武器・属性・使用方法をアプリが手元で集め、
/// 足りない入力の問い合わせ（サーバーの状態は変えない）のあと、[confirm] を付けて1回で宣言する。
/// 取消はアプリの中だけで済み、サーバーには送らない。
class BattleDeclareRequest {
  BattleDeclareRequest({this.skill});

  String? actor;
  String? skill;
  List<String>? targets;
  String? targetText;
  List<String>? cost;
  int? weapon;
  String? element;
  String? detail;
  bool confirm = false;

  /// 窓で選んだ答えを入れる。前の段階の答えを選び直したら、その後の答えは選び直してもらう。
  void answer(BattleNeed need, AdventureAnswer answer) {
    final first = answer.values.firstOrNull;
    switch (need.kind) {
      case 'skill':
        if (first != skill) _clearAfterSkill();
        skill = first;
      case 'target':
        if (answer.text != null) {
          targetText = answer.text;
          targets = null;
        } else {
          targets = answer.values;
          targetText = null;
        }
      case 'cost':
        cost = answer.values;
      case 'weapon':
        weapon = int.tryParse(first ?? '');
      case 'element':
        element = first;
      case 'detail':
        detail = first;
    }
  }

  void _clearAfterSkill() {
    targets = null;
    targetText = null;
    cost = null;
    weapon = null;
    element = null;
    detail = null;
  }

  Map<String, Object?> toJson() => {
    'actor': ?actor,
    'skill': ?skill,
    'targets': ?targets,
    'targetText': ?targetText,
    'cost': ?cost,
    'weapon': ?weapon,
    'element': ?element,
    'detail': ?detail,
    'confirm': confirm,
  };
}

/// まだ足りない入力。kind は skill・target・cost・weapon・element・detail。
/// min〜max 個選ぶ（repeat なら同じものを重ねて選べる）。number なら数量を入れる（max が上限）。decline は辞退のボタンの名前（辞退・行動終了）。
class BattleNeed {
  const BattleNeed({
    required this.kind,
    required this.title,
    this.choices = const [],
    this.min = 1,
    this.max = 1,
    this.number = false,
    this.freeText = false,
    this.detail = '',
    this.decline = '',
    this.repeat = false,
  });

  factory BattleNeed.fromJson(Map<String, dynamic> json) => BattleNeed(
    kind: json['kind']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    choices: [
      for (final c in json['choices'] as List<dynamic>? ?? [])
        if (c is Map<String, dynamic>) AdventureNeedChoice.fromJson(c),
    ],
    min: (json['min'] as num?)?.toInt() ?? 1,
    max: (json['max'] as num?)?.toInt() ?? 1,
    number: json['number'] == true,
    freeText: json['freeText'] == true,
    detail: json['detail']?.toString() ?? '',
    decline: json['decline']?.toString() ?? '',
    repeat: json['repeat'] == true,
  );

  final String kind;
  final String title;
  final List<AdventureNeedChoice> choices;
  final int min;
  final int max;
  final bool number;
  final bool freeText;
  final String detail;
  final String decline;

  /// 同じ対象を重ねて選べる（選んだ回数だけ同じ値を送る）。
  final bool repeat;

  /// 冒険の画面と同じ窓で選んでもらうための形。
  AdventureNeed toAdventureNeed() => AdventureNeed(
    kind: number ? 'number' : kind,
    title: title,
    choices: choices,
    min: min,
    max: max,
    freeText: freeText,
    detail: detail,
    inputLabel: '数量',
    repeat: repeat,
  );
}

/// バトルの宣言の結果。status は need・confirm（preview が処理予定）・done・stepwise・error。
class BattleDeclareOutcome {
  const BattleDeclareOutcome({
    required this.status,
    this.actor = '',
    this.message = '',
    this.skill = '',
    this.preview = '',
    this.need,
  });

  factory BattleDeclareOutcome.fromJson(Map<String, dynamic> json) =>
      BattleDeclareOutcome(
        status: json['status']?.toString() ?? 'error',
        actor: json['actor']?.toString() ?? '',
        message: json['message']?.toString() ?? '',
        skill: json['skill']?.toString() ?? '',
        preview: json['preview']?.toString() ?? '',
        need: json['need'] is Map<String, dynamic>
            ? BattleNeed.fromJson(json['need'] as Map<String, dynamic>)
            : null,
      );

  final String status;
  final String actor;
  final String message;
  final String skill;
  final String preview;
  final BattleNeed? need;
}
