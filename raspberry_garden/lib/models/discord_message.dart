/// チャットの1件。Discord の発言、またはアプリから送った発言。
/// 自分の発言か（[mine]）・アプリから送った発言か（[fromApp]）は Bot が決めて返す（ほかの人の利用者 ID は受け取らない）。
class DiscordMessage {
  const DiscordMessage({
    required this.user,
    required this.content,
    required this.time,
    this.iconUrl,
    this.mine = false,
    this.fromApp = false,
  });

  factory DiscordMessage.fromJson(Map<String, dynamic> json) => DiscordMessage(
    user: json['user']?.toString() ?? '',
    content: json['content']?.toString() ?? '',
    time: DateTime.tryParse(json['time']?.toString() ?? '') ?? DateTime.now(),
    iconUrl: json['iconUrl']?.toString(),
    mine: json['mine'] == true,
    fromApp: json['fromApp'] == true,
  );

  final String user;
  final String content;
  final DateTime time;
  final String? iconUrl;

  /// この端末の発言か。
  final bool mine;

  /// アプリから送った発言か。
  final bool fromApp;

  /// 中身を替えた発言（ログで宛先を外すときなど）。
  DiscordMessage withContent(String content) => DiscordMessage(
    user: user,
    content: content,
    time: time,
    iconUrl: iconUrl,
    mine: mine,
    fromApp: fromApp,
  );

  @override
  bool operator ==(Object other) =>
      other is DiscordMessage &&
      other.user == user &&
      other.content == content &&
      other.time == time &&
      other.iconUrl == iconUrl &&
      other.mine == mine &&
      other.fromApp == fromApp;

  @override
  int get hashCode => Object.hash(user, content, time, iconUrl, mine, fromApp);
}
