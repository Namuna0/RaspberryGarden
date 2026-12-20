import '../models/battle_status.dart';
import 'api_client.dart';
import 'battle_declare.dart';

export 'battle_declare.dart';

/// バトルの読み書き。戦況の読み取りと、バトルの操作（?enc・?battle start・?s 1 など）を送る。
class BattleApi {
  const BattleApi(this._api);

  final ApiClient _api;

  Future<BattleStatus> status({required String me}) async {
    final data = await _api.get('/api/battle/status', query: {'me': me}) as Map<String, dynamic>;
    return BattleStatus.fromJson(data);
  }

  /// バトルの操作を送る。操作の発言はチャットに残さず、Bot の案内だけがチャットに出る。
  Future<void> command({required String command, required String appUserId}) async {
    await _api.post('/api/battle/command', {'message': command, 'appUserId': appUserId});
  }

  /// アプリの全滅ロール（チャットの ?dthr はロールだけ。こちらは記録まで行う）。ダイスロールの結果と、データベースに記録した内容を返す。
  Future<WipeRollOutcome> wipe({required String appUserId}) async {
    final data = await _api.post('/api/battle/wipe', {'appUserId': appUserId}) as Map<String, dynamic>;
    return WipeRollOutcome.fromJson(data);
  }

  /// 戦闘を閉じる（?battle close）。閉じた結果の表示を返す（試しの戦闘では、HP などと状態を戦闘前に戻した記録も入る）。
  Future<String> close({required String appUserId}) async {
    final data = await _api.post('/api/battle/close', {'appUserId': appUserId}) as Map<String, dynamic>;
    return data['message']?.toString() ?? '';
  }

  /// バトルの宣言。足りない入力・処理予定を聞くだけなら、サーバーの状態は変わらない（confirm のときだけ宣言する）。
  Future<BattleDeclareOutcome> declare(BattleDeclareRequest request, {required String appUserId}) async {
    final data = await _api.post('/api/battle/declare', {'appUserId': appUserId, ...request.toJson()}) as Map<String, dynamic>;
    return BattleDeclareOutcome.fromJson(data);
  }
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
    records: [for (final r in json['records'] as List<dynamic>? ?? []) r.toString()],
    failure: json['failure']?.toString(),
    message: json['message']?.toString() ?? '',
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
