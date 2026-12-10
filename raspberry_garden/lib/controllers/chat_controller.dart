import 'dart:async';

import 'package:flutter/foundation.dart';

import '../api/chat_api.dart';
import '../models/discord_message.dart';

/// チャット画面の状態。3秒ごとに読み直し、発言を送る。
class ChatController extends ChangeNotifier {
  ChatController({required ChatApi chat, required this.userId}) : _chat = chat;

  static const _pollInterval = Duration(seconds: 3);

  final ChatApi _chat;

  /// この端末の利用者 ID（自分の発言の判定に使う）。
  final String userId;

  final List<DiscordMessage> _messages = [];
  Timer? _timer;
  String channelName = '';

  List<DiscordMessage> get messages => List.unmodifiable(_messages);

  Future<void> initialize() async {
    await Future.wait([refreshMessages(), _fetchChannelName()]);
    _timer = Timer.periodic(_pollInterval, (_) => refreshMessages());
  }

  Future<void> _fetchChannelName() async {
    try {
      channelName = await _chat.fetchChannelName();
      notifyListeners();
    } catch (e) {
      debugPrint('fetchChannelName error: $e');
    }
  }

  /// 発言を読み直す。変わったときだけ画面に知らせる。
  Future<void> refreshMessages() async {
    try {
      final fresh = await _chat.fetchMessages();
      if (listEquals(_messages, fresh)) return;
      _messages
        ..clear()
        ..addAll(fresh);
      notifyListeners();
    } catch (e) {
      debugPrint('refreshMessages error: $e');
    }
  }

  /// 発言を送る。失敗したときは例外を投げるので、呼び出し側で知らせる。
  Future<void> sendMessage(String text) async {
    await _chat.send(message: text, appUserId: userId);
    await refreshMessages();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
