import 'package:flutter/material.dart';

import '../api/admin_api.dart';
import '../api/api_client.dart';
import '../models/admin_data.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 管理者の画面。管理者パスワードを入れると、キャラクターの削除と、データベースの行の操作ができる。
/// パスワードはこの画面の中だけで覚え、端末には保存しない。
class AdminPage extends StatefulWidget {
  const AdminPage({super.key, required this.session, this.onOpenMenu});

  final AppSession session;
  final VoidCallback? onOpenMenu;

  @override
  State<AdminPage> createState() => _AdminPageState();
}

enum _AdminTab { characters, database }

class _AdminPageState extends State<AdminPage> {
  final _passwordCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();

  String? _password;
  bool _busy = false;
  String? _error;
  _AdminTab _tab = _AdminTab.characters;

  List<({String name, bool loggedIn})> _characters = [];
  List<AdminTable> _tables = [];
  AdminTable? _table;
  AdminRowsPage? _rows;

  AdminApi get _api => AdminApi(widget.session.api);

  @override
  void dispose() {
    _passwordCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  /// 処理中の印を出して [work] を行う。失敗したら理由を出す（パスワードの誤りなら、入力に戻す）。
  Future<T?> _run<T>(Future<T> Function() work) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      return await work();
    } on ApiException catch (e) {
      if (!mounted) return null;
      setState(() {
        _error = e.message;
        if (e.statusCode == 403 || e.statusCode == 429) _password = null;
      });
      return null;
    } catch (e) {
      if (mounted) setState(() => _error = '処理できませんでした。');
      return null;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _unlock() async {
    final password = _passwordCtrl.text;
    if (password.isEmpty) return;
    final tables = await _run(() => _api.tables(password));
    if (tables == null || !mounted) return;
    setState(() {
      _password = password;
      _tables = tables;
      _passwordCtrl.clear();
    });
    await _loadCharacters();
  }

  void _lock() => setState(() {
    _password = null;
    _characters = [];
    _tables = [];
    _table = null;
    _rows = null;
    _error = null;
  });

  Future<void> _loadCharacters() async {
    final password = _password;
    if (password == null) return;
    final list = await _run(() => _api.characters(password));
    if (list != null && mounted) setState(() => _characters = list);
  }

  // ───── キャラクターの削除 ─────

  Future<void> _deleteCharacter(String name) async {
    final password = _password;
    if (password == null) return;
    // 1回目：名前をもう一度入れてもらう
    final confirm = await showDialog<String>(
      context: context,
      builder: (_) => _ConfirmNameDialog(name: name),
    );
    if (confirm == null || !mounted) return;
    // 2回目：最後の確認
    final ok = await _confirm(
      title: '本当に削除しますか？',
      body:
          '《$name》のステータス・装備・所有品・所持金・設定・ログインの記録を、データベースから削除します。'
          '\n元には戻せません。',
      action: '削除する',
    );
    if (!ok || !mounted) return;
    final removed = await _run(
      () => _api.deleteCharacter(password, name: name, confirm: confirm),
    );
    if (removed == null || !mounted) return;
    await _showResult(
      '《$name》を削除しました',
      [for (final r in removed) '${r.table}：${r.rows}行'].join('\n'),
    );
    await _loadCharacters();
  }

  // ───── データベース ─────

  Future<void> _openTable(AdminTable table) async {
    setState(() {
      _table = table;
      _rows = null;
      _searchCtrl.clear();
    });
    await _loadRows();
  }

  Future<void> _loadRows({int offset = 0}) async {
    final password = _password;
    final table = _table;
    if (password == null || table == null) return;
    final page = await _run(
      () => _api.rows(
        password,
        table: table.name,
        search: _searchCtrl.text.trim(),
        offset: offset,
      ),
    );
    if (page != null && mounted) setState(() => _rows = page);
  }

  /// 行の編集（[row] が null なら追加）。保存・削除の前に、内容を確かめてもらう。
  Future<void> _editRow(AdminRow? row) async {
    final password = _password;
    final table = _table;
    if (password == null || table == null) return;
    final result = await showModalBottomSheet<_RowEdit>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _RowEditor(table: table, row: row),
    );
    if (result == null || !mounted) return;
    if (result.delete) {
      final ok = await _confirm(
        title: '行を削除しますか？',
        body:
            '${table.name} の行を削除します。元には戻せません。\n\n${adminRowSummary(table, row!, columns: 6)}',
        action: '削除する',
      );
      if (!ok || !mounted) return;
      final message = await _run(
        () => _api.delete(password, table: table.name, row: row),
      );
      if (message == null || !mounted) return;
      await _showResult('削除しました', message);
    } else {
      if (result.values.isEmpty) {
        await _showResult('変更はありません', '書き換えた列がありません。');
        return;
      }
      final changes = [
        for (final e in result.values.entries)
          '${e.key}：${e.value == null ? 'NULL' : _short(e.value)}',
      ].join('\n');
      final ok = await _confirm(
        title: row == null ? '行を追加しますか？' : '行を書き換えますか？',
        body: '${table.name}\n\n$changes',
        action: row == null ? '追加する' : '書き換える',
      );
      if (!ok || !mounted) return;
      final message = await _run(
        () => row == null
            ? _api.insert(password, table: table.name, values: result.values)
            : _api.update(
                password,
                table: table.name,
                row: row,
                values: result.values,
              ),
      );
      if (message == null || !mounted) return;
      await _showResult(row == null ? '追加しました' : '書き換えました', message);
    }
    await _loadRows(offset: _rows?.offset ?? 0);
  }

  static String _short(Object? value) {
    final text = value is String ? value : value.toString();
    return text.length > 120 ? '${text.substring(0, 120)}…' : text;
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SingleChildScrollView(child: Text(body)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('やめる'),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  /// 結果を窓で知らせる（データベースを変えた処理は、必ず結果を見せる）。
  Future<void> _showResult(String title, String body) => showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(child: Text(body)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text('閉じる'),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return GardenPage(
      header: PageHeader(
        title: '管理者',
        icon: Icons.admin_panel_settings_rounded,
        onMenu: widget.onOpenMenu,
      ),
      body: _password == null ? _lockedView() : _unlockedView(),
    );
  }

  Widget _card({required Widget child}) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.cream.withValues(alpha: 0.9),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: AppColors.petal),
    ),
    child: child,
  );

  Widget _errorText() => _error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            _error!,
            style: TextStyle(
              color: AppColors.danger,
              fontWeight: FontWeight.bold,
            ),
          ),
        );

  Widget _lockedView() => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    children: [
      _card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '管理者パスワードを入力してください。',
              style: TextStyle(
                color: AppColors.ink,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'キャラクターの削除と、データベースの操作ができます。',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _passwordCtrl,
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              decoration: const InputDecoration(
                labelText: '管理者パスワード',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _unlock(),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _unlock,
              icon: const Icon(Icons.lock_open_rounded),
              label: Text(_busy ? '確かめています…' : '開く'),
            ),
            _errorText(),
          ],
        ),
      ),
    ],
  );

  Widget _unlockedView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: SegmentedButton<_AdminTab>(
                segments: const [
                  ButtonSegment(
                    value: _AdminTab.characters,
                    icon: Icon(Icons.person_remove_rounded),
                    label: Text('キャラ削除'),
                  ),
                  ButtonSegment(
                    value: _AdminTab.database,
                    icon: Icon(Icons.storage_rounded),
                    label: Text('データベース'),
                  ),
                ],
                selected: {_tab},
                onSelectionChanged: (s) => setState(() => _tab = s.first),
              ),
            ),
            IconButton(
              tooltip: '閉じる（パスワードを忘れる）',
              onPressed: _lock,
              icon: const Icon(Icons.lock_rounded),
            ),
          ],
        ),
      ),
      if (_busy) const LinearProgressIndicator(),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: _errorText(),
      ),
      Expanded(
        child: _tab == _AdminTab.characters
            ? _charactersView()
            : _databaseView(),
      ),
    ],
  );

  Widget _charactersView() => RefreshIndicator(
    onRefresh: _loadCharacters,
    child: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Text(
          'プレイヤーキャラクター（${_characters.length}人）。削除するキャラクターの右のボタンを押してください。',
          style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
        ),
        const SizedBox(height: 8),
        for (final c in _characters)
          _card(
            child: Row(
              children: [
                Icon(Icons.person_rounded, color: AppColors.raspberry),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    c.name + (c.loggedIn ? '（ログイン中）' : ''),
                    style: TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: _busy ? null : () => _deleteCharacter(c.name),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.danger,
                  ),
                  icon: const Icon(Icons.delete_forever_rounded),
                  label: const Text('削除'),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  Widget _databaseView() {
    final table = _table;
    if (table == null) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            '表を選んでください（行の閲覧・編集・追加・削除ができます。表や列は増やせません）。',
            style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
          ),
          const SizedBox(height: 8),
          for (final t in _tables)
            Card(
              child: ListTile(
                leading: const Icon(Icons.table_chart_rounded),
                title: Text(t.name),
                subtitle: Text(
                  t.columns.map((c) => c.name).join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                onTap: () => _openTable(t),
              ),
            ),
        ],
      );
    }
    final page = _rows;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 16, 0),
          child: Row(
            children: [
              IconButton(
                tooltip: '表の一覧へ',
                onPressed: () => setState(() {
                  _table = null;
                  _rows = null;
                }),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              Expanded(
                child: Text(
                  table.name,
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: _busy ? null : () => _editRow(null),
                icon: const Icon(Icons.add_rounded),
                label: const Text('行を追加'),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _searchCtrl,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              isDense: true,
              hintText: '行の中の文字で絞り込む',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: () => _loadRows(),
                icon: const Icon(Icons.search_rounded),
              ),
            ),
            onSubmitted: (_) => _loadRows(),
          ),
        ),
        if (page != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(
              children: [
                IconButton(
                  onPressed: page.offset > 0 && !_busy
                      ? () => _loadRows(
                          offset: (page.offset - page.pageSize).clamp(
                            0,
                            page.offset,
                          ),
                        )
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Text(
                    page.total == 0
                        ? '行はありません'
                        : '${page.offset + 1}～${page.offset + page.rows.length}行目 / 全${page.total}行',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.inkSoft, fontSize: 12),
                  ),
                ),
                IconButton(
                  onPressed: page.offset + page.pageSize < page.total && !_busy
                      ? () => _loadRows(offset: page.offset + page.pageSize)
                      : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            children: [
              for (final row in page?.rows ?? const <AdminRow>[])
                Card(
                  child: ListTile(
                    title: Text(
                      adminRowSummary(table, row),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    trailing: const Icon(Icons.edit_rounded),
                    onTap: _busy ? null : () => _editRow(row),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// キャラクターの削除の1回目の確認：名前をもう一度入れてもらう。一致したら、入れた名前を返す。
class _ConfirmNameDialog extends StatefulWidget {
  const _ConfirmNameDialog({required this.name});

  final String name;

  @override
  State<_ConfirmNameDialog> createState() => _ConfirmNameDialogState();
}

class _ConfirmNameDialogState extends State<_ConfirmNameDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final matches = _ctrl.text.trim() == widget.name;
    return AlertDialog(
      title: Text('《${widget.name}》を削除'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('押し間違いを防ぐため、確認としてキャラクターの名前を入力してください。'),
          const SizedBox(height: 12),
          TextField(
            controller: _ctrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: widget.name,
              border: const OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('やめる'),
        ),
        TextButton(
          onPressed: matches
              ? () => Navigator.of(context).pop(_ctrl.text.trim())
              : null,
          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
          child: const Text('次へ'),
        ),
      ],
    );
  }
}

/// 行の編集の結果。delete なら削除、そうでなければ values（変えた列 → 値）を書く。
class _RowEdit {
  const _RowEdit({this.values = const {}, this.delete = false});

  final Map<String, Object?> values;
  final bool delete;
}

/// 行の編集（[row] が null なら追加）。列ごとの入力欄と、NULL にする印。
class _RowEditor extends StatefulWidget {
  const _RowEditor({required this.table, this.row});

  final AdminTable table;
  final AdminRow? row;

  @override
  State<_RowEditor> createState() => _RowEditorState();
}

class _RowEditorState extends State<_RowEditor> {
  late final Map<String, TextEditingController> _ctrls = {
    for (final c in widget.table.columns)
      c.name: TextEditingController(
        text: adminEditText(c, widget.row?.values[c.name]),
      ),
  };
  late final Map<String, bool> _nulls = {
    for (final c in widget.table.columns)
      // 追加のときは、既定の値がある列・NULL にできる列は送らない（NULL の印を付けておく）
      c.name: widget.row == null
          ? c.hasDefault || c.nullable
          : widget.row!.values[c.name] == null,
  };
  String? _error;

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final values = <String, Object?>{};
    try {
      for (final c in widget.table.columns) {
        final isNull = _nulls[c.name] == true;
        final value = adminValueOf(c, _ctrls[c.name]!.text, isNull: isNull);
        final row = widget.row;
        if (row == null) {
          // 追加：NULL の印の列は送らない（表の既定の値になる）
          if (!isNull) values[c.name] = value;
        } else if (!adminSameValue(c, row.values[c.name], value)) {
          values[c.name] = value;
        }
      }
    } on FormatException catch (e) {
      setState(() => _error = e.message);
      return;
    }
    Navigator.of(context).pop(_RowEdit(values: values));
  }

  @override
  Widget build(BuildContext context) {
    final adding = widget.row == null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        decoration: BoxDecoration(
          color: AppColors.cream,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 12, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${widget.table.name}：${adding ? '行を追加' : '行を編集'}',
                      style: TextStyle(
                        color: AppColors.ink,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  if (!adding)
                    TextButton.icon(
                      onPressed: () => Navigator.of(
                        context,
                      ).pop(const _RowEdit(delete: true)),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.danger,
                      ),
                      icon: const Icon(Icons.delete_rounded),
                      label: const Text('行を削除'),
                    ),
                ],
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Text(
                  _error!,
                  style: TextStyle(
                    color: AppColors.danger,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
                children: [for (final c in widget.table.columns) _field(c)],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('やめる'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton(
                      onPressed: _save,
                      child: Text(adding ? '追加の確認へ' : '変更の確認へ'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _field(AdminColumn c) {
    final isNull = _nulls[c.name] == true;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${c.name}（${c.type}）',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ),
              if (c.nullable || c.hasDefault)
                FilterChip(
                  label: Text(
                    widget.row == null && c.hasDefault ? '既定の値' : 'NULL',
                  ),
                  selected: isNull,
                  onSelected: (v) => setState(() => _nulls[c.name] = v),
                ),
            ],
          ),
          const SizedBox(height: 4),
          TextField(
            controller: _ctrls[c.name],
            enabled: !isNull,
            minLines: 1,
            maxLines: c.isJson ? 10 : 3,
            style: TextStyle(
              fontSize: 13,
              fontFamily: c.isJson ? 'monospace' : null,
            ),
            decoration: const InputDecoration(
              isDense: true,
              border: OutlineInputBorder(),
            ),
          ),
        ],
      ),
    );
  }
}
