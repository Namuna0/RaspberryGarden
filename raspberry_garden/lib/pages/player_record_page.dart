import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/player_record.dart';
import '../navigation/app_section.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/adventure/area_parts.dart';
import '../widgets/battle/battle_controls.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/character/sheet_parts.dart';
import '../widgets/garden_page.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';

/// 「プレイヤー記録」。ログイン中のキャラクターを登録しているプレイヤーの、名前・キャラクターの枠・プレイヤーアイテム。
/// まだ登録していなければユーザー名を決める。プレイヤー名は、名前の横の鉛筆からいつでも変えられる。
/// キャラクターの枠でできるのは、前からのキャラクターを空いている枠に登録することと、その登録の解除だけ。
class PlayerRecordPage extends StatefulWidget {
  const PlayerRecordPage({
    super.key,
    required this.session,
    this.active = true,
    this.onOpenMenu,
  });

  final AppSession session;

  /// 表示されているか。表示に切り替わったときに読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;

  @override
  State<PlayerRecordPage> createState() => _PlayerRecordPageState();
}

class _PlayerRecordPageState extends State<PlayerRecordPage> {
  final _name = TextEditingController();
  final _character = TextEditingController();
  final _password = TextEditingController();

  PlayerRecord? _record;
  String? _error;
  bool _needsLogin = false;
  bool _loading = false;

  /// 登録を送っているか。
  bool _busy = false;

  /// パスワードの欄を出すか（パスワードのあるキャラクターだと分かってから出す）。
  bool _needPassword = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant PlayerRecordPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _character.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final record = await widget.session.player.record(
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() {
        _record = record;
        _needsLogin = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _needsLogin = e.statusCode == 409;
        _error = e.message;
      });
    } catch (e) {
      debugPrint('player record load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// サーバーに送り、結果を必ず窓で見せる。できたら、返ってきた記録に替える。
  Future<void> _send(
    String title,
    Future<PlayerRecord> Function() send, {
    required String done,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    PlayerRecord? record;
    var message = done;
    try {
      record = await send();
    } on ApiException catch (e) {
      message = e.message;
      if (mounted && e.data?['passwordRequired'] == true) _needPassword = true;
    } catch (e) {
      debugPrint('player record send error: $e');
      message = '送信できませんでした。記録できたかは、読み直して確かめてください。';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (record == null) return;
      _record = record;
      _needPassword = false;
      _name.clear();
      _character.clear();
      _password.clear();
    });
    await showRunResult(
      context,
      title: title,
      ok: record != null,
      message: message,
    );
  }

  Future<void> _create() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      return showRunResult(
        context,
        title: 'ユーザー名の登録',
        ok: false,
        message: 'ユーザー名を入力してください。',
      );
    }
    await _send(
      'ユーザー名の登録',
      () => widget.session.player.create(
        appUserId: widget.session.userId,
        name: name,
      ),
      done: 'ユーザー名を「$name」に決めました。',
    );
  }

  /// プレイヤー名を変える。
  Future<void> _rename(String now) async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(now: now),
    );
    if (name == null || !mounted) return;
    await _send(
      'プレイヤー名の変更',
      () => widget.session.player.rename(
        appUserId: widget.session.userId,
        name: name,
      ),
      done: 'プレイヤー名を「$now」から「$name」に変えました。',
    );
  }

  /// 確かめてから、キャラクターの登録を解除する。
  Future<void> _remove(PlayerRecord record, String character) async {
    final ok = await confirmAction(
      context,
      title: '「$character」の登録を解除する',
      body: [
        '「${record.name}」の枠から外します。キャラクターのデータは消えません。',
        'また登録するときは、そのキャラクターのパスワードが要ります（決めてある場合）。',
        if (character == record.character)
          '今ログインしているキャラクターです。解除すると、ほかの登録してあるキャラクターでログインするまで、「${record.name}」の記録は出ません。',
      ].join('\n'),
      action: '解除する',
    );
    if (!ok || !mounted) return;
    await _send(
      '登録の解除',
      () => widget.session.player.removeCharacter(
        appUserId: widget.session.userId,
        character: character,
      ),
      done: '「$character」の登録を解除しました。',
    );
  }

  Future<void> _add() async {
    final character = _character.text.trim();
    if (character.isEmpty) {
      return showRunResult(
        context,
        title: 'キャラクターの登録',
        ok: false,
        message: 'キャラクター名を入力してください。',
      );
    }
    await _send(
      'キャラクターの登録',
      () => widget.session.player.addCharacter(
        appUserId: widget.session.userId,
        character: character,
        password: _needPassword ? _password.text : '',
      ),
      done: '「$character」を登録しました。',
    );
  }

  @override
  Widget build(BuildContext context) => GardenPage(
    header: PageHeader(
      title: AppSection.playerRecord.label,
      icon: AppSection.playerRecord.icon,
      onMenu: widget.onOpenMenu,
    ),
    body: _body(),
  );

  Widget _body() {
    if (_needsLogin) {
      return CharacterLoginCard(
        session: widget.session,
        onLoggedIn: (_) => _load(),
      );
    }
    if (_error case final error?) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            InfoCard(text: error),
            TextButton.icon(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('読み直す'),
            ),
          ],
        ),
      );
    }
    final record = _record;
    if (record == null) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.raspberry),
      );
    }
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          if (!record.registered)
            _createCard(record)
          else ...[
            _nameCard(record),
            const SizedBox(height: 12),
            _slotsCard(record),
            const SizedBox(height: 12),
            _itemsCard(record),
            if (record.hasRoom) ...[const SizedBox(height: 12), _addCard()],
          ],
        ],
      ),
    );
  }

  Widget _card(IconData icon, String title, List<Widget> children) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(icon: icon, title: title),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );

  TextStyle get _value => TextStyle(
    color: AppColors.ink,
    fontSize: 14.5,
    fontWeight: FontWeight.bold,
    height: 1.5,
  );

  Widget _nameCard(PlayerRecord record) =>
      _card(Icons.history_edu_rounded, 'プレイヤー名', [
        Row(
          children: [
            Expanded(
              child: Text(record.name, style: _value.copyWith(fontSize: 18)),
            ),
            IconButton(
              tooltip: 'プレイヤー名を変える',
              visualDensity: VisualDensity.compact,
              onPressed: _busy ? null : () => _rename(record.name),
              icon: Icon(
                Icons.edit_rounded,
                size: 18,
                color: AppColors.raspberry,
              ),
            ),
          ],
        ),
      ]);

  Widget _slotsCard(PlayerRecord record) => _card(
    Icons.groups_rounded,
    'キャラクター',
    [
      for (final (i, slot) in record.slots.indexed) ...[
        if (i > 0) Divider(height: 16, color: AppColors.petal),
        Text(
          'キャラクター${i + 1}${slot.ticket.isEmpty ? '' : '/${slot.ticket}'}',
          style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
        ),
        Row(
          children: [
            Expanded(
              child: Text(
                slot.character.isEmpty ? '（空き）' : slot.character,
                style: slot.character.isEmpty
                    ? _value.copyWith(
                        color: AppColors.inkSoft,
                        fontWeight: FontWeight.normal,
                      )
                    : _value,
              ),
            ),
            if (slot.character.isNotEmpty && slot.character == record.character)
              Text(
                'ログイン中',
                style: TextStyle(
                  color: AppColors.raspberry,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            if (slot.character.isNotEmpty) ...[
              const SizedBox(width: 10),
              Tooltip(
                message: '「${slot.character}」の登録を解除する',
                child: BattlePillButton(
                  label: '解除',
                  style: 'secondary',
                  onTap: _busy || record.lastOne
                      ? null
                      : () => _remove(record, slot.character),
                ),
              ),
            ],
          ],
        ),
      ],
      if (record.lastOne) ...[
        const SizedBox(height: 10),
        Text('登録が1人だけのあいだは、解除できません（この記録を開けなくなるため）。', style: sheetHint),
      ],
    ],
  );

  Widget _itemsCard(PlayerRecord record) =>
      _card(Icons.auto_awesome_rounded, 'プレイヤーアイテム', [
        if (record.items.isEmpty)
          Text('まだ持っていません。', style: sheetHint)
        else
          for (final item in record.items)
            Text('${item.name}×${item.count}', style: _value),
      ]);

  Widget _createCard(
    PlayerRecord record,
  ) => _card(Icons.history_edu_rounded, 'ユーザー名を決める', [
    Text(
      'あなたのユーザー名（プレイヤー名）を決めてください。「${record.character}」がキャラクター1になります。\n'
      'アチーブメントとプレイヤーアイテムは、このユーザー名に記録します。名前は、あとからこの画面で変えられます。\n'
      'もうユーザー名があるときは、そこに登録してあるキャラクターでログインしてから、「${record.character}」を登録してください。',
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
    const SizedBox(height: 12),
    BattlePillButton(
      label: _busy ? '記録中…' : 'この名前に決める',
      style: 'primary',
      onTap: _busy ? null : _create,
    ),
  ]);

  Widget _addCard() => _card(Icons.person_add_alt_1_rounded, 'キャラクターを登録する', [
    Text('前からいる自分のキャラクターを、空いている枠に登録できます。', style: sheetHint),
    const SizedBox(height: 10),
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
    const SizedBox(height: 12),
    BattlePillButton(
      label: _busy ? '記録中…' : '登録する',
      style: 'primary',
      onTap: _busy ? null : _add,
    ),
  ]);
}

/// 新しいプレイヤー名を入れる窓。決めた名前を返して閉じる（やめたら null）。
class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.now});

  final String now;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _name = TextEditingController(text: widget.now);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// 決められる名前（空と、今と同じ名前のときは null）。
  String? get _next {
    final name = _name.text.trim();
    return name.isEmpty || name == widget.now ? null : name;
  }

  void _submit() {
    if (_next case final name?) Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    icon: Icon(Icons.edit_rounded, color: AppColors.raspberry, size: 32),
    title: const Text('プレイヤー名を変える'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('50文字まで。アチーブメントとプレイヤーアイテムは、そのまま引き継がれます。', style: sheetHint),
          const SizedBox(height: 10),
          TextField(
            key: const ValueKey('rename-name'),
            controller: _name,
            autofocus: true,
            maxLength: 50,
            onChanged: (_) => setState(() {}),
            onSubmitted: (_) => _submit(),
            decoration: sheetField('新しい名前').copyWith(counterText: ''),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('やめる'),
      ),
      TextButton(
        onPressed: _next == null ? null : _submit,
        child: const Text('変える'),
      ),
    ],
  );
}
