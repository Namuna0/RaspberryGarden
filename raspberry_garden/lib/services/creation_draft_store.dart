import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/character_creation.dart';

/// 作りかけのキャラクターを端末に保存する（キャラクター作成の画面を閉じても、続きから作れる）。
class CreationDraftStore {
  const CreationDraftStore();

  static const _key = 'character_creation_draft';

  Future<CharacterDraft?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final text = prefs.getString(_key);
    if (text == null || text.isEmpty) return null;
    try {
      final json = jsonDecode(text);
      return json is Map<String, dynamic>
          ? CharacterDraft.fromJson(json)
          : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> save(CharacterDraft draft) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(draft.toJson()));
  }

  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
