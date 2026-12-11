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
  bool _disposed = false;

  /// 読み直しの途中か。途中でもう一度頼まれたら、終わったあとに一度だけ読み直す。
  bool _refreshing = false;
  bool _refreshAgain = false;

  String channelName = '';

  List<DiscordMessage> get messages => List.unmodifiable(_messages);

  Future<void> initialize() async {
    await Future.wait([refreshMessages(), _fetchChannelName()]);
    // 読んでいる間に画面が閉じられていたら、読み直しの時計は動かさない。
    if (_disposed) return;
    _timer = Timer.periodic(_pollInterval, (_) => refreshMessages());
  }

  Future<void> _fetchChannelName() async {
    try {
      final name = await _chat.fetchChannelName();
      if (_disposed) return;
      channelName = name;
      notifyListeners();
    } catch (e) {
      debugPrint('fetchChannelName error: $e');
    }
  }

  /// 発言を読み直す。変わったときだけ画面に知らせる。
  /// 前の読み直しが終わっていないときは重ねて読まない（遅れて届いた古い返事で、新しい一覧を上書きしないため）。
  Future<void> refreshMessages() async {
    if (_refreshing) {
      _refreshAgain = true;
      return;
    }
    _refreshing = true;
    try {
      do {
        _refreshAgain = false;
        final fresh = await _chat.fetchMessages(me: userId);
        if (_disposed) return;
        if (!listEquals(_messages, fresh)) {
          _messages
            ..clear()
            ..addAll(fresh);
          notifyListeners();
        }
      } while (_refreshAgain);
    } catch (e) {
      debugPrint('refreshMessages error: $e');
    } finally {
      _refreshing = false;
    }
  }

  /// 発言を送る。失敗したときは例外を投げるので、呼び出し側で知らせる。
  Future<void> sendMessage(String text) async {
    await _chat.send(message: text, appUserId: userId);
    await refreshMessages();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
