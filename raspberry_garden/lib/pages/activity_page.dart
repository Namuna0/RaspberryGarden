import 'package:flutter/material.dart';

import '../api/adventure_api.dart';
import '../api/api_client.dart';
import '../models/activity_state.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/activity/quest_parts.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/character/sheet_parts.dart';
import '../widgets/garden_page.dart';
import '../widgets/page_header.dart';

/// 活動の画面。今日の残り回数（宿・クエスト・採取）と、行動不能・最後に訪れた町を出す。
/// 受注中のクエストは、進み具合を出し、押すと全文を見て放棄できる。
/// 回数は表示だけで、宣言の処理が既存のコマンド（?inn・?quest・?gather）で記録する。
class ActivityPage extends StatefulWidget {
  const ActivityPage({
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
  State<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends State<ActivityPage> {
  ActivityState? _state;
  List<AcceptedQuest> _quests = const [];

  /// 受注中のクエストを読めない理由（読めたら空）。
  String _questError = '';
  bool _needsLogin = false;
  String? _error;
  bool _loading = false;

  /// クエストの放棄を送っているあいだ。
  bool _abandoning = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant ActivityPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    // IndexedStack で先に作られているため、表示に切り替わったときに読み直す（宣言やログインの反映）。
    if (widget.active && !oldWidget.active) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final me = widget.session.userId;
      final current = await widget.session.character.current(me: me);
      if (!mounted) return;
      if (!current.loggedIn) {
        setState(() {
          _needsLogin = true;
          _state = null;
        });
        return;
      }
      final (text, quests) = await (
        widget.session.character.text(path: '/api/character/appstate', me: me),
        _loadQuests(me),
      ).wait;
      if (!mounted) return;
      setState(() {
        _needsLogin = false;
        _state = readActivityState(text.text);
        _quests = quests.quests;
        _questError = quests.message;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _needsLogin = e.statusCode == 409;
        _error = _needsLogin ? null : e.message;
      });
    } catch (e) {
      debugPrint('activity load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 受注中のクエスト。読めなくても、ほかの活動は出す。
  Future<({List<AcceptedQuest> quests, String message})> _loadQuests(
    String me,
  ) async {
    try {
      return await widget.session.character.acceptedQuests(me: me);
    } catch (e) {
      debugPrint('accepted quests load error: $e');
      return (quests: const <AcceptedQuest>[], message: '受注中のクエストを読めませんでした');
    }
  }

  /// クエストの窓（全文と進み具合）を開く。放棄を選んで確かめたら、1個放棄する。
  Future<void> _openQuest(AcceptedQuest quest) async {
    final abandon = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) => QuestSheet(
        quest: quest,
        onAbandon: quest.abandon.isEmpty
            ? null
            : () async {
                final ok = await confirmAction(
                  sheet,
                  title: '《${quest.name}》を放棄する',
                  body: [
                    if (quest.count > 1) '受注中の${quest.count}個のうち、1個を放棄します。',
                    'このクエストの進行状況は失われます。',
                  ].join('\n'),
                  action: '放棄する',
                  color: AppColors.danger,
                );
                if (ok && sheet.mounted) Navigator.of(sheet).pop(true);
              },
      ),
    );
    if (abandon == true && mounted) await _abandon(quest);
  }

  /// クエストを1個放棄する。結果は必ず窓で見せてから、読み直す。
  Future<void> _abandon(AcceptedQuest quest) async {
    if (_abandoning) return;
    setState(() => _abandoning = true);
    final session = widget.session;
    var ok = false;
    String message;
    var records = const <String>[];
    try {
      final outcome = await session.adventure.declare(
        AdventureDeclareRequest(quest.abandon),
        appUserId: session.userId,
      );
      ok = outcome.status == 'done';
      message = ok ? outcome.log.join('\n') : outcome.message;
      records = outcome.records;
      // ここで見せるので、冒険の画面ではもう出さない
      if (outcome.resultId.isNotEmpty && ok) {
        session.seenResultId = outcome.resultId;
      }
    } on ApiException catch (e) {
      message = e.message;
    } catch (e) {
      debugPrint('quest abandon error: $e');
      message = '送信できませんでした。放棄できたかは、受注中のクエストを読み直して確かめてください。';
    }
    if (!mounted) return;
    setState(() => _abandoning = false);
    await showRunResult(
      context,
      title: 'クエストの放棄',
      ok: ok,
      message: message,
      record: records.join('\n\n'),
    );
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => GardenPage(
    header: PageHeader(
      title: '活動',
      icon: Icons.event_note_rounded,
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
    if (_error != null) {
      return Center(
        child: Container(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          decoration: descriptionCard(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.ink, height: 1.6),
              ),
              const SizedBox(height: 6),
              TextButton.icon(
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('読み直す'),
              ),
            ],
          ),
        ),
      );
    }
    final state = _state;
    if (state == null) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.raspberry),
      );
    }
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 16),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          _Card(
            title: '今日の活動',
            icon: Icons.wb_sunny_rounded,
            children: [
              if (state.counts.isEmpty)
                Text(
                  '今日の残り回数を読めませんでした',
                  style: TextStyle(color: AppColors.inkSoft),
                )
              else
                LayoutBuilder(
                  builder: (context, box) {
                    final wide = box.maxWidth >= 330;
                    final tiles = [
                      for (final c in state.counts) _CountTile(count: c),
                    ];
                    return wide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              for (final (i, t) in tiles.indexed) ...[
                                if (i > 0) const SizedBox(width: 8),
                                Expanded(child: t),
                              ],
                            ],
                          )
                        : Column(
                            children: [
                              for (final (i, t) in tiles.indexed) ...[
                                if (i > 0) const SizedBox(height: 8),
                                t,
                              ],
                            ],
                          );
                  },
                ),
              const SizedBox(height: 10),
              Text(
                '回数は毎日 午前6時に戻ります',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Card(
            title: '状態',
            icon: Icons.favorite_rounded,
            children: [
              _InfoRow(
                icon: Icons.bedtime_rounded,
                label: '行動不能',
                value: state.down.isEmpty ? 'なし' : state.down,
                color: state.down.isEmpty ? null : AppColors.danger,
              ),
              const Divider(height: 18),
              _InfoRow(
                icon: Icons.location_city_rounded,
                label: '最後に訪れた町',
                value: state.lastTown.isEmpty ? 'なし' : state.lastTown,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _Card(
            title: '受注中のクエスト',
            icon: Icons.assignment_rounded,
            children: [
              if (_quests.isEmpty)
                Text(
                  _questError.isEmpty ? '受注中のクエストはありません' : _questError,
                  style: TextStyle(color: AppColors.inkSoft, height: 1.6),
                )
              else ...[
                for (final q in _quests) ...[
                  QuestTile(
                    quest: q,
                    onTap: _abandoning ? null : () => _openQuest(q),
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  'クエストを押すと、全文の確認と放棄ができます。\n納品と報酬の受け取りは、冒険ページの「宣言できること」から宣言します。',
                  style: TextStyle(fontSize: 12, color: AppColors.inkSoft),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

/// 見出し付きのカード。
class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.icon,
    required this.children,
  });

  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
    decoration: descriptionCard(radius: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.raspberry),
            const SizedBox(width: 6),
            Text(
              title,
              style: TextStyle(
                color: AppColors.raspberry,
                fontSize: 15,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...children,
      ],
    ),
  );
}

/// 回数1つ（宿・クエスト・採取）。残り／上限と、使った分が分かる丸。
class _CountTile extends StatelessWidget {
  const _CountTile({required this.count});

  final ActivityCount count;

  static IconData _icon(String label) => switch (label) {
    '宿' => Icons.hotel_rounded,
    'クエスト' => Icons.assignment_rounded,
    _ => Icons.spa_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final c = count;
    final color = c.spent ? AppColors.inkSoft : AppColors.raspberry;
    return Semantics(
      container: true,
      label: '${c.label} 残り${c.left}回 上限${c.limit}回',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        decoration: glassCard(radius: 16, opacity: c.spent ? .6 : .86),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: c.spent ? .5 : 1),
                  ),
                  child: Icon(_icon(c.label), size: 15, color: Colors.white),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    c.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '${c.left}',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: color,
                    ),
                  ),
                  TextSpan(
                    text: ' / ${c.limit}',
                    style: TextStyle(fontSize: 14, color: AppColors.inkSoft),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 4,
              runSpacing: 4,
              children: [
                for (var i = 0; i < c.limit.clamp(0, 10); i++)
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: i < c.left ? color : Colors.transparent,
                      border: Border.all(color: color, width: 1.2),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              c.spent ? '今日は使い切りました' : '残り${c.left}回',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11, color: AppColors.inkSoft),
            ),
          ],
        ),
      ),
    );
  }
}

/// 状態の1行（行動不能・最後に訪れた町）。
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, size: 18, color: color ?? AppColors.raspberry),
      const SizedBox(width: 8),
      Text(label, style: TextStyle(color: AppColors.ink)),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value,
          textAlign: TextAlign.end,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: color ?? AppColors.ink,
          ),
        ),
      ),
    ],
  );
}
