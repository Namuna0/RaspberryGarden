/// 今ログインしているキャラクター（/api/character/current）。
class CurrentCharacter {
  const CurrentCharacter({required this.loggedIn, this.name});

  factory CurrentCharacter.fromJson(Map<String, dynamic> json) => CurrentCharacter(
        loggedIn: json['loggedIn'] == true,
        name: json['name'] as String?,
      );

  final bool loggedIn;
  final String? name;
}

/// キャラクターの表示用の文章（ステータス・装備・所有品など）。
class CharacterText {
  const CharacterText({required this.name, required this.text});

  factory CharacterText.fromJson(Map<String, dynamic> json) => CharacterText(
        name: json['name']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
      );

  static final _pageMark = RegExp(r'✥ページ(\d+)');

  final String name;
  final String text;

  /// 所有品の「✥ページN」から、今のページ番号を読む。無ければ null。
  int? get page {
    final m = _pageMark.firstMatch(text);
    return m == null ? null : int.parse(m.group(1)!);
  }
}
