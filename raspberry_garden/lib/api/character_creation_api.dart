import '../models/character_creation.dart';
import 'api_client.dart';

/// キャラクター作成：種族・クラス・ライフパスの一覧と、新しいキャラクターの登録。
class CharacterCreationApi {
  const CharacterCreationApi(this._api);

  final ApiClient _api;

  Future<CreationData> data() async {
    final json =
        await _api.get('/api/character/creation-data') as Map<String, dynamic>;
    return CreationData.fromJson(json);
  }

  /// 登録する。Bot は、チャットで ?chain にまとめて入力するのと同じコマンド（?login・?set sta・?set vit…・
  /// ?add sta・?set res・?coin・?stg など）を順に処理し、実行したコマンドと表示を records で返す。
  /// 同じ名前のキャラクターがもういるときは、Bot が断る（ApiException の statusCode が 409）。
  /// 途中のコマンドが断られたときは、そこで止めて ApiException（data に records）になる。
  Future<CreationOutcome> create(Map<String, Object?> request) async {
    final json =
        await _api.post('/api/character/create', request)
            as Map<String, dynamic>;
    return CreationOutcome.fromJson(json, request['name'].toString());
  }
}

/// 登録の結果。
class CreationOutcome {
  const CreationOutcome({required this.name, this.records = const []});

  factory CreationOutcome.fromJson(Map<String, dynamic> json, String name) =>
      CreationOutcome(
        name: json['name']?.toString() ?? name,
        records: recordsOf(json),
      );

  /// 返事の records（実行したコマンドと、その表示）。
  static List<String> recordsOf(Map<String, dynamic>? json) => [
    for (final r in json?['records'] as List<dynamic>? ?? const []) r.toString(),
  ];

  /// 登録したキャラクターの名前。
  final String name;

  /// 実行したコマンドと、その表示（ステータス・装備・所持金・所有品）。
  final List<String> records;
}
