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
  const CharacterText({
    required this.name,
    required this.text,
    this.shownPage,
    this.currentPage,
  });

  factory CharacterText.fromJson(Map<String, dynamic> json) => CharacterText(
        name: json['name']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
        shownPage: (json['page'] as num?)?.toInt(),
        currentPage: (json['currentPage'] as num?)?.toInt(),
      );

  static final _pageMark = RegExp(r'✥ページ(\d+)');

  final String name;
  final String text;

  /// Bot が答えた、この文章のページ（ページのある画面だけ）。
  final int? shownPage;

  /// キャラクターが今使っているページ（ページのある画面だけ）。コマンドは、このページに働く。
  final int? currentPage;

  /// この文章のページ番号。Bot の答えが無ければ、文章の「✥ページN」から読む。それも無ければ null。
  int? get page {
    if (shownPage != null) return shownPage;
    final m = _pageMark.firstMatch(text);
    return m == null ? null : int.parse(m.group(1)!);
  }
}
