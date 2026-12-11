/// チャットの1件。Discord の発言、またはアプリから送った発言。
class DiscordMessage {
  const DiscordMessage({
    required this.user,
    required this.content,
    required this.time,
    this.appUserId,
    this.iconUrl,
    this.mine,
    this.fromApp,
  });

  factory DiscordMessage.fromJson(Map<String, dynamic> json) {
    final mine = json['mine'];
    final fromApp = json['fromApp'];
    return DiscordMessage(
      user: json['user']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      time: DateTime.tryParse(json['time']?.toString() ?? '') ?? DateTime.now(),
      appUserId: json['appUserId']?.toString(),
      iconUrl: json['iconUrl']?.toString(),
      mine: mine is bool ? mine : null,
      fromApp: fromApp is bool ? fromApp : null,
    );
  }

  final String user;
  final String content;
  final DateTime time;

  /// アプリの利用者 ID。古い Bot だけが返す（今の Bot は、ほかの人の ID を知らせないために返さず、
  /// 代わりに [mine] と [fromApp] を返す）。
  final String? appUserId;
  final String? iconUrl;

  /// この端末の発言か（Bot が決めて返す）。古い Bot は返さないので null。
  final bool? mine;

  /// アプリから送った発言か（Bot が返す）。古い Bot は返さないので null。
  final bool? fromApp;

  /// アプリの利用者が送った発言か。
  bool get isFromApp => fromApp ?? appUserId != null;

  /// 自分（利用者 ID が [myUserId] の端末）の発言か。Bot が教えてくれないときは、利用者 ID を比べて決める。
  bool isMine(String myUserId) => mine ?? (appUserId != null && appUserId == myUserId);

  @override
  bool operator ==(Object other) =>
      other is DiscordMessage &&
      other.user == user &&
      other.content == content &&
      other.time == time &&
      other.appUserId == appUserId &&
      other.iconUrl == iconUrl &&
      other.mine == mine &&
      other.fromApp == fromApp;

  @override
  int get hashCode => Object.hash(user, content, time, appUserId, iconUrl, mine, fromApp);
}
