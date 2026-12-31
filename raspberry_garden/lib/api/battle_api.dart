import '../utils/discord_text.dart';
import '../models/battle_status.dart';
import 'api_client.dart';
import 'battle_declare.dart';

export 'battle_declare.dart';

/// バトルの読み書き。戦況の読み取りと、バトルの操作（?enc・?battle start・?s 1 など）を送る。
class BattleApi {
  const BattleApi(this._api, {this.adventure = false});

  final ApiClient _api;

  /// 冒険の画面の中で出している戦闘か。自分が参加している戦闘だけを読み、操作する（ほかの人の戦闘には触れない）。
  final bool adventure;

  /// 冒険の画面の中の戦闘で使うもの。
  BattleApi get inAdventure => BattleApi(_api, adventure: true);

  Map<String, Object?> _body(String appUserId) => {'appUserId': appUserId, if (adventure) 'adventure': true};

  Future<BattleStatus> status({required String me}) async {
    final data = await _api.get('/api/battle/status', query: {'me': me, if (adventure) 'adventure': 'true'}) as Map<String, dynamic>;
    return BattleStatus.fromJson(data);
  }

  /// バトルの操作を送る。操作の発言はチャットに残さず、Bot の案内だけがチャットに出る。
  /// 断られたら、その理由を返す（通ったら空）。
  Future<String> command({required String command, required String appUserId}) async {
    final data = await _api.post('/api/battle/command', {'message': command, ..._body(appUserId)});
    return data is Map<String, dynamic> ? data['refusal']?.toString() ?? '' : '';
  }

  /// アプリの全滅ロール（チャットの ?dthr はロールだけ。こちらは記録まで行う）。ダイスロールの結果と、データベースに記録した内容を返す。
  Future<WipeRollOutcome> wipe({required String appUserId}) async {
    final data = await _api.post('/api/battle/wipe', _body(appUserId)) as Map<String, dynamic>;
    return WipeRollOutcome.fromJson(data);
  }

  /// 降参（代表者だけ）。パーティー全員が HP0・《戦闘不能》になって戦闘が終わり、続けて全滅ロールの結果が記録される。
  /// 試しの戦闘では、全滅ロールは行われない。
  Future<SurrenderOutcome> surrender({required String appUserId}) async {
    final data = await _api.post('/api/battle/surrender', _body(appUserId)) as Map<String, dynamic>;
    return SurrenderOutcome.fromJson(data);
  }

  /// 戦闘を閉じる（?battle close）。閉じた結果の表示を返す（試しの戦闘では、HP などと状態を戦闘前に戻した記録も入る）。
  /// 進行ロールの途中の戦闘は閉じられない（打ち切るのは、メニューの緊急停止だけ）。
  Future<String> close({required String appUserId}) async {
    final data = await _api.post('/api/battle/close', _body(appUserId)) as Map<String, dynamic>;
    return data['message']?.toString() ?? '';
  }

  /// バトルの宣言。足りない入力・処理予定を聞くだけなら、サーバーの状態は変わらない（confirm のときだけ宣言する）。
  Future<BattleDeclareOutcome> declare(BattleDeclareRequest request, {required String appUserId}) async {
    final data = await _api.post('/api/battle/declare', {..._body(appUserId), ...request.toJson()}) as Map<String, dynamic>;
    return BattleDeclareOutcome.fromJson(data);
  }
}

/// 降参の結果：誰の HP がいくつから 0 になったかと、続けて行った全滅ロール（試しの戦闘では null）。
class SurrenderOutcome {
  const SurrenderOutcome({this.members = const [], this.message = '', this.wipe});

  factory SurrenderOutcome.fromJson(Map<String, dynamic> json) => SurrenderOutcome(
    members: [for (final m in json['members'] as List<dynamic>? ?? []) m.toString()],
    message: appText(json['message']?.toString() ?? ''),
    wipe: switch (json['wipe']) {
      final Map<String, dynamic> wipe => WipeRollOutcome.fromJson(wipe),
      _ => null,
    },
  );

  final List<String> members;

  /// 処理に時間がかかって、結果を待たずに返したときの知らせ。
  final String message;
  final WipeRollOutcome? wipe;

  /// 窓に出す文。
  String get text => [
    '✥降参',
    if (message.isNotEmpty) message,
    if (members.isNotEmpty) members.join('\n'),
    if (wipe case final w?) w.text,
  ].join('\n\n');
}

/// 全滅ロールの結果。failure があれば記録できなかった（それまでの記録は戻してある）。
class WipeRollOutcome {
  const WipeRollOutcome({
    required this.ok,
    this.headline = '',
    this.records = const [],
    this.failure,
    this.message = '',
  });

  factory WipeRollOutcome.fromJson(Map<String, dynamic> json) => WipeRollOutcome(
    ok: json['ok'] == true,
    headline: json['headline']?.toString() ?? '',
    records: [for (final r in json['records'] as List<dynamic>? ?? []) appText(r.toString())],
    failure: json['failure']?.toString(),
    message: appText(json['message']?.toString() ?? ''),
  );

  final bool ok;

  /// 1d6 の出目と、ルールの文。
  final String headline;

  /// 実行したコマンドの表示（記録した内容）と、記録できなかったことの知らせ。
  final List<String> records;
  final String? failure;

  /// 処理に時間がかかって、結果を待たずに返したときの知らせ。
  final String message;

  /// 窓に出す文。
  String get text => [
    '✥全滅ロール',
    if (headline.isNotEmpty) headline,
    if (message.isNotEmpty) message,
    if (failure case final f?) '✥記録できませんでした\n$f',
    if (records.isNotEmpty) '✥記録した内容\n${records.join('\n\n')}',
  ].join('\n\n');
}
