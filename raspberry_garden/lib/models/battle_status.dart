/// 戦況（/api/battle/status）。戦闘が無いときは inCombat が false。
class BattleStatus {
  const BattleStatus({
    required this.inCombat,
    this.busy = false,
    this.started = false,
    this.resultPhase = false,
    this.turn = 0,
    this.activeTeam = '',
    this.actionable = const [],
    this.actors = const [],
  });

  factory BattleStatus.fromJson(Map<String, dynamic> json) {
    return BattleStatus(
      inCombat: json['inCombat'] == true,
      busy: json['busy'] == true,
      started: json['started'] == true,
      resultPhase: json['resultPhase'] == true,
      turn: (json['turn'] as num?)?.toInt() ?? 0,
      activeTeam: json['activeTeam']?.toString() ?? '',
      actionable: (json['actionable'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      actors: (json['actors'] as List<dynamic>? ?? [])
          .map((e) => BattleActor.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  static const none = BattleStatus(inCombat: false);

  final bool inCombat;
  final bool busy;
  final bool started;
  final bool resultPhase;
  final int turn;
  final String activeTeam;

  /// 今行動できるキャラクターの名前。
  final List<String> actionable;
  final List<BattleActor> actors;
}

class BattleResource {
  const BattleResource({required this.name, required this.value, required this.max});

  factory BattleResource.fromJson(Map<String, dynamic> json) => BattleResource(
        name: json['name']?.toString() ?? '',
        value: (json['value'] as num?)?.toDouble() ?? 0,
        max: (json['max'] as num?)?.toDouble() ?? 0,
      );

  final String name;
  final double value;
  final double max;
}

class BattleActor {
  const BattleActor({
    required this.id,
    required this.name,
    required this.team,
    required this.isNpc,
    required this.mine,
    required this.state,
    required this.act,
    required this.resources,
    required this.buffs,
  });

  factory BattleActor.fromJson(Map<String, dynamic> json) => BattleActor(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        team: json['team']?.toString() ?? '',
        isNpc: json['isNpc'] == true,
        mine: json['mine'] == true,
        state: json['state']?.toString() ?? '',
        act: (json['act'] as num?)?.toDouble() ?? 0,
        resources: (json['resources'] as List<dynamic>? ?? [])
            .map((e) => BattleResource.fromJson(e as Map<String, dynamic>))
            .toList(),
        buffs: (json['buffs'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
      );

  final String id;
  final String name;
  final String team;
  final bool isNpc;
  final bool mine;
  final String state;
  final double act;
  final List<BattleResource> resources;
  final List<String> buffs;

  /// 味方か（味方以外はエネミー）。
  bool get isAlly => team == '味方';

  /// 名前で資源を探す（無ければ null）。
  BattleResource? resource(String name) {
    for (final r in resources) {
      if (r.name == name) return r;
    }
    return null;
  }

  /// HP の現在値（資源が無ければ null）。
  double? get hp => resource('HP')?.value;
}
