import '../models/discord_message.dart';
import 'api_client.dart';

/// チャット（Discord の部屋）の読み書き。
class ChatApi {
  const ChatApi(this._api);

  final ApiClient _api;

  Future<String> fetchChannelName() async {
    final data = await _api.get('/api/discord/channel') as Map<String, dynamic>;
    return data['name']?.toString() ?? '';
  }

  /// 発言の一覧。me（この端末の利用者 ID）を伝えると、Bot が自分の発言に印を付けて返す。
  Future<List<DiscordMessage>> fetchMessages({required String me}) async {
    final data = await _api.get('/api/discord/messages', query: {'me': me}) as List<dynamic>;
    return data.map((e) => DiscordMessage.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// アプリの利用者として発言する。コマンド（?s 1 など）も同じ経路で送る。
  Future<void> send({required String message, required String appUserId}) async {
    await _api.post('/api/discord/send', {'message': message, 'appUserId': appUserId}, switchesCharacter: isLoginCommand(message));
  }
}
