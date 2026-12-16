import '../models/adventure_status.dart';
import '../models/discord_message.dart';
import 'api_client.dart';

/// 冒険の画面の読み書き。宣言の操作は、現在地のエリアのチャンネルで処理される。
class AdventureApi {
  const AdventureApi(this._api);

  final ApiClient _api;

  /// 今いるエリアと、宣言の案内。ログインしていないときは 409 の ApiException になる。
  Future<AdventureStatus> status({required String me}) async {
    final data =
        await _api.get('/api/adventure', query: {'me': me})
            as Map<String, dynamic>;
    return AdventureStatus.fromJson(data);
  }

  /// 今宣言できること（チャンネルには何も出さない）。押したときに ?dec 行動名 を送る。
  Future<AdventureChoices> choices({required String me}) async {
    final data =
        await _api.get('/api/adventure/choices', query: {'me': me})
            as Map<String, dynamic>;
    return AdventureChoices(
      message: data['message']?.toString() ?? '',
      choices: [
        for (final c in data['choices'] as List<dynamic>? ?? [])
          AdventureDeclaration(
            label: (c as Map<String, dynamic>)['label']?.toString() ?? '',
            area: c['area'] == true,
          ),
      ],
    );
  }

  /// 宣言の操作（?dec・?dec 行動名・?s 番号・?y・?n）を送る。結果は現在地のエリアのチャンネルに出る。
  Future<void> command({
    required String command,
    required String appUserId,
  }) async {
    await _api.post('/api/adventure/command', {
      'message': command,
      'appUserId': appUserId,
    });
  }

  /// ログから発言する。現在地のエリアのチャンネルに出し、コマンドならそのチャンネルで実行される。
  Future<void> send({
    required String message,
    required String appUserId,
  }) async {
    await _api.post('/api/adventure/send', {
      'message': message,
      'appUserId': appUserId,
    });
  }

  /// 現在地のエリアのチャンネルの最近の発言（古い順）。
  Future<AdventureLog> log({required String me}) async {
    final data =
        await _api.get('/api/adventure/log', query: {'me': me})
            as Map<String, dynamic>;
    return AdventureLog(
      channel: data['channel']?.toString() ?? '',
      messages: [
        for (final m in data['messages'] as List<dynamic>? ?? [])
          DiscordMessage.fromJson(m as Map<String, dynamic>),
      ],
    );
  }
}

/// エリアのチャンネルの記録。
class AdventureLog {
  const AdventureLog({required this.channel, required this.messages});

  final String channel;
  final List<DiscordMessage> messages;
}

/// 今宣言できること。message は宣言できない理由（戦闘中など。無ければ空）。
class AdventureChoices {
  const AdventureChoices({required this.choices, this.message = ''});

  final List<AdventureDeclaration> choices;
  final String message;
}

/// 宣言できること1つ。label は一覧の名前（?dec に付けて送る）、area はエリア・施設の行動か。
class AdventureDeclaration {
  const AdventureDeclaration({required this.label, this.area = false});

  final String label;
  final bool area;
}
