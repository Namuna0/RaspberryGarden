import 'dart:async';

import 'package:flutter/foundation.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../api/adventure_api.dart';
import '../api/api_client.dart';
import '../api/chat_api.dart';
import '../models/discord_message.dart';

/// チャットで発言する場所。Bot の部屋（仮置きのチャンネル）か、キャラクターが今いるエリアのチャンネル。
enum ChatTarget { bot, area }

/// チャット画面の状態。3秒ごとに読み直し、発言を送る。
class ChatController extends ChangeNotifier {
  ChatController({
    required ChatApi chat,
    required this.userId,
    AdventureApi? adventure,
  }) : _chat = chat,
       _adventure = adventure;

  static const _pollInterval = Duration(seconds: 3);

  /// 選んだ発言の場所を覚えておく鍵（次に開いたときも同じ場所にする）。
  static const targetKey = 'chat_target';

  final ChatApi _chat;
  final AdventureApi? _adventure;

  /// 今いるエリアを選べるか（エリアの API を渡されたときだけ）。
  bool get canUseArea => _adventure != null;

  ChatTarget _target = ChatTarget.bot;

  /// 今の発言の場所。
  ChatTarget get target => _target;

  /// 場所を切り替えるたびに増やす（切り替える前に頼んだ読み直しの返事は捨てる）。
  int _generation = 0;

  /// この端末の利用者 ID（自分の発言の判定に使う）。
  final String userId;

  final List<DiscordMessage> _messages = [];
  Timer? _timer;
  bool _disposed = false;

  /// 読み直しの途中か。途中でもう一度頼まれたら、終わったあとに一度だけ読み直す。
  bool _refreshing = false;
  bool _refreshAgain = false;

  String _botChannel = '';
  String _areaChannel = '';

  /// 今の場所のチャンネル名（まだ分からなければ空）。
  String get channelName => _target == ChatTarget.bot ? _botChannel : _areaChannel;

  /// 読み直しに失敗したときの知らせ（つながらないなど）。読めたら消える。
  String? error;

  /// 今いるエリアを選んでいて、キャラクターにログインしていないため読めないとき（ログインの欄を出す）。
  bool needsLogin = false;

  bool _active = true;

  /// 表示中で、アプリが前に出ているか。隠れている間は読み直さない。表示に戻ったら、すぐ読み直す。
  bool get active => _active;
  set active(bool value) {
    if (_active == value) return;
    _active = value;
    if (value && _timer != null) refreshMessages();
  }

  List<DiscordMessage> get messages => List.unmodifiable(_messages);

  Future<void> initialize() async {
    if (canUseArea) {
      try {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getString(targetKey) == ChatTarget.area.name) _target = ChatTarget.area;
      } catch (e) {
        debugPrint('chat target error: $e');
      }
      if (_disposed) return;
    }
    await Future.wait([refreshMessages(), _fetchChannelName()]);
    // 読んでいる間に画面が閉じられていたら、読み直しの時計は動かさない。
    if (_disposed) return;
    _timer = Timer.periodic(_pollInterval, (_) {
      if (_active) refreshMessages();
    });
  }

  Future<void> _fetchChannelName() async {
    try {
      final name = await _chat.fetchChannelName();
      if (_disposed) return;
      _botChannel = name;
      notifyListeners();
    } catch (e) {
      debugPrint('fetchChannelName error: $e');
    }
  }

  /// 発言の場所を切り替える。今の一覧を消して、新しい場所の発言を読み直す。選んだ場所は覚えておく。
  Future<void> selectTarget(ChatTarget value) async {
    if (value == _target || (value == ChatTarget.area && !canUseArea)) return;
    _target = value;
    _generation++;
    _messages.clear();
    error = null;
    needsLogin = false;
    notifyListeners();
    SharedPreferences.getInstance()
        .then((prefs) => prefs.setString(targetKey, value.name))
        .ignore();
    await refreshMessages();
  }

  /// 今の場所の発言を読む（エリアのときは、チャンネル名も覚える）。
  Future<List<DiscordMessage>> _fetch() async {
    if (_target == ChatTarget.bot) return _chat.fetchMessages(me: userId);
    final log = await _adventure!.log(me: userId);
    _areaChannel = log.channel;
    return log.messages;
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
        final generation = _generation;
        final areaBefore = _areaChannel;
        final List<DiscordMessage> fresh;
        try {
          fresh = await _fetch();
        } catch (_) {
          // 読んでいる間に場所を切り替えていたら、前の場所の失敗は知らせずに読み直す
          if (generation != _generation) {
            _refreshAgain = true;
            continue;
          }
          rethrow;
        }
        if (_disposed) return;
        // 読んでいる間に場所を切り替えていたら、この返事は捨てて読み直す
        if (generation != _generation) {
          _refreshAgain = true;
          continue;
        }
        final changed = !listEquals(_messages, fresh) || areaBefore != _areaChannel;
        if (changed) {
          _messages
            ..clear()
            ..addAll(fresh);
        }
        if (changed || error != null || needsLogin) {
          error = null;
          needsLogin = false;
          notifyListeners();
        }
      } while (_refreshAgain);
    } on ApiException catch (e) {
      // 今いるエリアは、ログインしたキャラクターのエリア。ログインしていなければ、知らせの代わりにログインの欄を出す
      if (_target == ChatTarget.area && e.statusCode == 409) {
        if (!_disposed && (!needsLogin || error != null || _messages.isNotEmpty)) {
          needsLogin = true;
          error = null;
          _messages.clear();
          notifyListeners();
        }
        return;
      }
      debugPrint('refreshMessages error: $e');
      if (!_disposed && error != e.message) {
        error = e.message;
        notifyListeners();
      }
    } catch (e) {
      debugPrint('refreshMessages error: $e');
      final message = e is ApiException ? e.message : '通信できませんでした';
      if (!_disposed && error != message) {
        error = message;
        notifyListeners();
      }
    } finally {
      _refreshing = false;
    }
  }

  /// 発言を送る。失敗したときは例外を投げるので、呼び出し側で知らせる。
  Future<void> sendMessage(String text) async {
    if (_target == ChatTarget.area) {
      await _adventure!.send(message: text, appUserId: userId);
    } else {
      await _chat.send(message: text, appUserId: userId);
    }
    await refreshMessages();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    super.dispose();
  }
}
