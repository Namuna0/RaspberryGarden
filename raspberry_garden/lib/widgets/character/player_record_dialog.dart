import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../models/player_record.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import 'sheet_parts.dart';

/// プレイヤー記録の窓を開く。
Future<void> showPlayerRecord(BuildContext context, AppSession session) =>
    showDialog<void>(
      context: context,
      builder: (_) => PlayerRecordDialog(session: session),
    );

/// プレイヤー記録の窓。まだユーザー名が無ければ決め、あれば記録を見せて、前からのキャラクターを追加できる。
/// 結果は窓の中に出す。
class PlayerRecordDialog extends StatefulWidget {
  const PlayerRecordDialog({super.key, required this.session});

  final AppSession session;

  @override
  State<PlayerRecordDialog> createState() => _PlayerRecordDialogState();
}

class _PlayerRecordDialogState extends State<PlayerRecordDialog> {
  final _name = TextEditingController();
  final _character = TextEditingController();
  final _password = TextEditingController();

  PlayerRecord? _record;
  bool _busy = false;
  bool _needPassword = false;
  String? _done;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run(() => widget.session.player.record(me: widget.session.userId));
  }

  @override
  void dispose() {
    _name.dispose();
    _character.dispose();
    _password.dispose();
    super.dispose();
  }

  /// サーバーに送り、返ってきた記録を出す。できたら [done]、できなければ理由を出す。
  Future<void> _run(
    Future<PlayerRecord> Function() send, {
    String? done,
  }) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _done = null;
    });
    try {
      final record = await send();
      if (!mounted) return;
      setState(() {
        _record = record;
        _done = done;
        _needPassword = false;
        _character.clear();
        _password.clear();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        if (e.data?['passwordRequired'] == true) _needPassword = true;
        _error = e.message;
      });
    } catch (e) {
      debugPrint('player record error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _create() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'ユーザー名を入力してください。');
      return;
    }
    _run(
      () => widget.session.player.create(
        appUserId: widget.session.userId,
        name: name,
      ),
      done: 'ユーザー名を「$name」に決めました。',
    );
  }

  void _add() {
    final character = _character.text.trim();
    if (character.isEmpty) {
      setState(() => _error = 'キャラクター名を入力してください。');
      return;
    }
    _run(
      () => widget.session.player.addCharacter(
        appUserId: widget.session.userId,
        character: character,
        password: _needPassword ? _password.text : '',
      ),
      done: '「$character」を登録しました。',
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = _record;
    final canCreate = record != null && !record.registered;
    final canAdd = record != null && record.registered && record.hasRoom;
    return AlertDialog(
      icon: Icon(
        Icons.auto_stories_rounded,
        color: AppColors.raspberry,
        size: 36,
      ),
      title: const Text('プレイヤー記録'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (record == null && _error == null)
              const Center(child: CircularProgressIndicator()),
            if (canCreate) ..._createForm(record),
            if (record != null && record.registered) ..._recordLines(record),
            if (canAdd) ..._addForm(),
            if (_done case final done?) _notice(done, AppColors.raspberry),
            if (_error case final error?) _notice(error, AppColors.danger),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('閉じる'),
        ),
        if (canCreate || canAdd)
          TextButton(
            onPressed: _busy ? null : (canCreate ? _create : _add),
            child: Text(
              _busy
                  ? '記録中…'
                  : canCreate
                  ? 'この名前に決める'
                  : '登録する',
            ),
          ),
      ],
    );
  }

  Widget _notice(String text, Color color) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Text(
      text,
      style: TextStyle(
        color: color,
        fontSize: 12.5,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  List<Widget> _createForm(PlayerRecord record) => [
    Text(
      'あなたのユーザー名（プレイヤー名）を決めてください。「${record.character}」がキャラクター1になります。\n'
      'アチーブメントとプレイヤーアイテムは、このユーザー名に記録します。あとから変えることはできません。',
      style: sheetHint,
    ),
    const SizedBox(height: 10),
    TextField(
      key: const ValueKey('player-name'),
      controller: _name,
      enabled: !_busy,
      maxLength: 50,
      onSubmitted: (_) => _create(),
      decoration: sheetField('ユーザー名').copyWith(counterText: ''),
    ),
  ];

  List<Widget> _recordLines(PlayerRecord record) => [
    _line('プレイヤー名', record.name),
    for (final (i, slot) in record.slots.indexed)
      _line(
        'キャラクター${i + 1}${slot.ticket.isEmpty ? '' : '/${slot.ticket}'}',
        slot.character.isEmpty ? '（空き）' : slot.character,
        faint: slot.character.isEmpty,
      ),
    const SizedBox(height: 10),
    Text(
      '●プレイヤーアイテム',
      style: TextStyle(
        color: AppColors.raspberry,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      ),
    ),
    Text(
      record.itemsText,
      style: TextStyle(color: AppColors.ink, fontSize: 13.5, height: 1.6),
    ),
  ];

  Widget _line(String label, String value, {bool faint = false}) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '【$label】',
            style: TextStyle(color: AppColors.inkSoft),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              color: faint ? AppColors.inkSoft : AppColors.ink,
              fontWeight: faint ? FontWeight.normal : FontWeight.bold,
            ),
          ),
        ],
      ),
      style: const TextStyle(fontSize: 13.5, height: 1.5),
    ),
  );

  List<Widget> _addForm() => [
    const SizedBox(height: 14),
    Text('前からいる自分のキャラクターを、空いている枠に登録できます。', style: sheetHint),
    const SizedBox(height: 8),
    TextField(
      key: const ValueKey('player-character'),
      controller: _character,
      enabled: !_busy,
      onSubmitted: (_) => _add(),
      // 名前を変えたら、パスワードはそのキャラクターのものではないので消す
      onChanged: (_) {
        if (!_needPassword) return;
        setState(() {
          _needPassword = false;
          _password.clear();
        });
      },
      decoration: sheetField('キャラクター名'),
    ),
    if (_needPassword) ...[
      const SizedBox(height: 8),
      TextField(
        key: const ValueKey('player-character-password'),
        controller: _password,
        enabled: !_busy,
        obscureText: true,
        autocorrect: false,
        enableSuggestions: false,
        onSubmitted: (_) => _add(),
        decoration: sheetField('キャラクターのパスワード'),
      ),
    ],
  ];
}
