/// チャットの1件。Discord の発言、またはアプリから送った発言。
class DiscordMessage {
  const DiscordMessage({
    required this.user,
    required this.content,
    required this.time,
    this.appUserId,
    this.iconUrl,
  });

  factory DiscordMessage.fromJson(Map<String, dynamic> json) {
    return DiscordMessage(
      user: json['user']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      time: DateTime.tryParse(json['time']?.toString() ?? '') ?? DateTime.now(),
      appUserId: json['appUserId']?.toString(),
      iconUrl: json['iconUrl']?.toString(),
    );
  }

  final String user;
  final String content;
  final DateTime time;

  /// アプリの利用者 ID。アプリから送った発言だけに入る（Bot や Discord 側の発言は null）。
  final String? appUserId;
  final String? iconUrl;

  /// アプリの利用者が送った発言か。
  bool get isFromApp => appUserId != null;

  @override
  bool operator ==(Object other) =>
      other is DiscordMessage &&
      other.user == user &&
      other.content == content &&
      other.time == time &&
      other.appUserId == appUserId &&
      other.iconUrl == iconUrl;

  @override
  int get hashCode => Object.hash(user, content, time, appUserId, iconUrl);
}
