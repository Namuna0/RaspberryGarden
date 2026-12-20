/// 今ログインしているキャラクター（/api/character/current）。
class CurrentCharacter {
  const CurrentCharacter({required this.loggedIn, this.name, this.iconUrl});

  factory CurrentCharacter.fromJson(Map<String, dynamic> json) => CurrentCharacter(
        loggedIn: json['loggedIn'] == true,
        name: json['name'] as String?,
        iconUrl: switch (json['iconUrl']) {
          final String url when url.isNotEmpty => url,
          _ => null,
        },
      );

  final bool loggedIn;
  final String? name;

  /// 顔アイコンの URL（設定していなければ null）。
  final String? iconUrl;
}

/// キャラクターの表示用の文章（ステータス・装備・所有品など）。
class CharacterText {
  const CharacterText({
    required this.name,
    required this.text,
    this.shownPage,
    this.currentPage,
    this.defense,
    this.skillLimit,
  });

  factory CharacterText.fromJson(Map<String, dynamic> json) => CharacterText(
        name: json['name']?.toString() ?? '',
        text: json['text']?.toString() ?? '',
        shownPage: (json['page'] as num?)?.toInt(),
        currentPage: (json['currentPage'] as num?)?.toInt(),
        defense: (json['defense'] as num?)?.toDouble(),
        skillLimit: (json['skillLimit'] as num?)?.toInt(),
      );

  static final _pageMark = RegExp(r'✥ページ(\d+)');

  final String name;
  final String text;

  /// Bot が答えた、この文章のページ（ページのある画面だけ）。
  final int? shownPage;

  /// キャラクターが今使っているページ（ページのある画面だけ）。コマンドは、このページに働く。
  final int? currentPage;

  /// 防御点（装備の画面だけ。装備アイテムとパッシブスキルから求めた値で、アプリにだけ出す）。無ければ null。
  final double? defense;

  /// 装備できるスキルの数（装備の画面だけ。レベルと特性・ライフパスなどの効果から求めた値で、アプリにだけ出す）。無ければ null。
  final int? skillLimit;

  /// この文章のページ番号。Bot の答えが無ければ、文章の「✥ページN」から読む。それも無ければ null。
  int? get page {
    if (shownPage != null) return shownPage;
    final m = _pageMark.firstMatch(text);
    return m == null ? null : int.parse(m.group(1)!);
  }
}
