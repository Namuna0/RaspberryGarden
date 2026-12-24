/// キャラクターの枠。[character] が空なら空き。[ticket] は、枠を増やしたアイテムの名前（はじめの枠は空）。
typedef PlayerSlot = ({String character, String ticket});

/// プレイヤー記録（ユーザー名・キャラクターの枠・プレイヤーアイテム）。
class PlayerRecord {
  const PlayerRecord({
    this.name = '',
    this.character = '',
    this.slots = const [],
    this.items = const [],
  });

  factory PlayerRecord.fromJson(Map<String, dynamic> json) {
    List<Map<String, dynamic>> list(String key) =>
        (json[key] as List? ?? const [])
            .whereType<Map<String, dynamic>>()
            .toList();
    return PlayerRecord(
      name: json['name']?.toString() ?? '',
      character: json['character']?.toString() ?? '',
      slots: [
        for (final s in list('slots'))
          (
            character: s['character']?.toString() ?? '',
            ticket: s['ticket']?.toString() ?? '',
          ),
      ],
      items: [
        for (final i in list('items'))
          (
            name: i['name']?.toString() ?? '',
            count: (i['count'] as num?)?.toInt() ?? 0,
          ),
      ],
    );
  }

  /// ユーザー名。ログイン中のキャラクターをまだ登録していなければ空。
  final String name;

  /// ログイン中のキャラクター。
  final String character;
  final List<PlayerSlot> slots;
  final List<({String name, int count})> items;

  bool get registered => name.isNotEmpty;
  bool get hasRoom => slots.any((s) => s.character.isEmpty);

  /// 「七色の精霊×1, …」。無ければ「なし」。
  String get itemsText => items.isEmpty
      ? 'なし'
      : [for (final i in items) '${i.name}×${i.count}'].join(', ');
}
