import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/achievement.dart';
import '../models/character_growth.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/adventure/area_parts.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/character/player_record_dialog.dart';
import '../widgets/character/sheet_parts.dart';
import '../widgets/garden_page.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';

/// キャラクター記録の「アチーブメント」。達成したものを押すと、報酬をログイン中のキャラクターが受け取る。
/// 達成と受け取りの記録はプレイヤー（ユーザー名）に付くので、キャラクターを替えても続く。
class AchievementPage extends StatefulWidget {
  const AchievementPage({
    super.key,
    required this.session,
    required this.title,
    required this.icon,
    this.active = true,
    this.onOpenMenu,
    this.subHeader,
  });

  final AppSession session;
  final String title;
  final IconData icon;

  /// 表示されているか。表示に切り替わったときに読み直す。
  final bool active;
  final VoidCallback? onOpenMenu;
  final Widget? subHeader;

  @override
  State<AchievementPage> createState() => _AchievementPageState();
}

class _AchievementPageState extends State<AchievementPage> {
  Achievements? _all;
  String? _error;
  bool _needsLogin = false;
  bool _loading = false;

  /// 受け取りを送っているアチーブメント（送っているあいだは、ほかも押せない）。
  String? _claiming;

  /// 開いている分類。
  final _open = <String>{};

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant AchievementPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final all = await widget.session.achievement.list(
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() {
        _all = all;
        _needsLogin = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _needsLogin = e.statusCode == 409;
        _error = e.message;
      });
    } catch (e) {
      debugPrint('achievement load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 報酬を受け取る。結果は必ず窓で見せてから、一覧を読み直す。
  Future<void> _claim(Achievement achievement) async {
    if (_claiming != null) return;
    setState(() => _claiming = achievement.id);
    CharacterRunResult result;
    try {
      result = await widget.session.achievement.claim(
        appUserId: widget.session.userId,
        id: achievement.id,
      );
    } on ApiException catch (e) {
      result = CharacterRunResult(ok: false, message: e.message);
    } catch (e) {
      debugPrint('achievement claim error: $e');
      result = const CharacterRunResult(
        ok: false,
        message: '送信できませんでした。受け取れたかは、一覧を読み直して確かめてください。',
      );
    }
    if (!mounted) return;
    setState(() => _claiming = null);
    await showRunResult(
      context,
      title: '${achievement.rewardText}の受け取り',
      ok: result.ok,
      message: result.message.isEmpty && result.ok
          ? '${_all?.name ?? ''}が${achievement.rewardText}を獲得しました。'
          : result.message,
      record: result.record,
    );
    if (mounted) await _load();
  }

  /// プレイヤー記録の窓。ユーザー名を決めたかもしれないので、閉じたら読み直す。
  Future<void> _openPlayer() async {
    await showPlayerRecord(context, widget.session);
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) => GardenPage(
    header: withSubHeader(
      PageHeader(
        title: widget.title,
        icon: widget.icon,
        onMenu: widget.onOpenMenu,
      ),
      widget.subHeader,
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
    final all = _all;
    if (all == null) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.raspberry),
      );
    }
    final ready = all.ready;
    final sections = all.sections;
    // 件数が多いので、見えている行だけを組み立てる
    final rows = <Widget Function()>[
      if (all.message.isNotEmpty) () => InfoCard(text: all.message),
      () => _Summary(all: all, onPlayer: _openPlayer),
      if (ready.isNotEmpty) ...[
        () => const _Heading(text: '受け取れるアチーブメント'),
        for (final a in ready) () => _row(a),
      ],
      for (final MapEntry(key: name, value: list) in sections.entries) ...[
        () => _SectionBar(
          name: name,
          achieved: list
              .where((a) => a.state != AchievementState.locked)
              .length,
          total: list.length,
          open: _open.contains(name),
          onTap: () => setState(
            () => _open.contains(name) ? _open.remove(name) : _open.add(name),
          ),
        ),
        if (_open.contains(name))
          for (final a in list) () => _row(a),
      ],
    ];
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 20),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (_, i) => rows[i](),
      ),
    );
  }

  Widget _row(Achievement a) => _AchievementCard(
    achievement: a,
    claiming: _claiming == a.id,
    onClaim: a.state == AchievementState.ready && _claiming == null
        ? () => _claim(a)
        : null,
  );
}

/// 達成した数と、報酬を受け取るキャラクター。
class _Summary extends StatelessWidget {
  const _Summary({required this.all, required this.onPlayer});

  final Achievements all;
  final VoidCallback onPlayer;

  @override
  Widget build(BuildContext context) {
    final total = all.items.length;
    return AreaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.emoji_events_rounded,
                size: 20,
                color: AppColors.raspberry,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '達成 ${all.achieved}/$total',
                  style: TextStyle(
                    color: AppColors.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: onPlayer,
                icon: const Icon(Icons.auto_stories_rounded, size: 18),
                label: const Text('プレイヤー記録'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : all.achieved / total,
              minHeight: 8,
              color: AppColors.raspberry,
              backgroundColor: AppColors.petal,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '記録は、プレイヤーの全てのキャラクターで共通です。報酬は、ログイン中の${all.name}が受け取ります。',
            style: TextStyle(
              color: AppColors.inkSoft,
              fontSize: 12.5,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
    child: Text(
      '✿ $text',
      style: TextStyle(color: AppColors.raspberry, fontWeight: FontWeight.bold),
    ),
  );
}

/// 分類の見出し。押すと中身を開く・閉じる。
class _SectionBar extends StatelessWidget {
  const _SectionBar({
    required this.name,
    required this.achieved,
    required this.total,
    required this.open,
    required this.onTap,
  });

  final String name;
  final int achieved;
  final int total;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    expanded: open,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(16, 12, 10, 12),
        decoration: descriptionCard(radius: 18),
        child: Row(
          children: [
            Expanded(
              child: Text(
                '❖ $name',
                style: TextStyle(
                  color: AppColors.raspberry,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            Text(
              '$achieved/$total',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 13),
            ),
            Icon(
              open ? Icons.expand_less_rounded : Icons.expand_more_rounded,
              color: AppColors.inkSoft,
            ),
          ],
        ),
      ),
    ),
  );
}

/// アチーブメント1件。達成していて未受け取りなら、受け取るボタンを出す。
class _AchievementCard extends StatelessWidget {
  const _AchievementCard({
    required this.achievement,
    required this.claiming,
    this.onClaim,
  });

  final Achievement achievement;
  final bool claiming;
  final VoidCallback? onClaim;

  @override
  Widget build(BuildContext context) {
    final a = achievement;
    final locked = a.state == AchievementState.locked;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      decoration: descriptionCard(radius: 18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  a.text,
                  style: TextStyle(
                    color: locked ? AppColors.inkSoft : AppColors.ink,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  a.rewardText,
                  style: TextStyle(
                    color: locked ? AppColors.inkSoft : AppColors.raspberry,
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (a.note.isNotEmpty)
                  Text(
                    a.note,
                    style: TextStyle(
                      color: AppColors.inkSoft,
                      fontSize: 11.5,
                      height: 1.5,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          switch (a.state) {
            AchievementState.ready => FilledButton(
              onPressed: onClaim,
              child: Text(claiming ? '記録中…' : '受け取る'),
            ),
            AchievementState.claimed => Text(
              '受取済み',
              style: TextStyle(
                color: AppColors.raspberry,
                fontSize: 12.5,
                fontWeight: FontWeight.bold,
              ),
            ),
            AchievementState.locked => Text(
              '未達成',
              style: TextStyle(color: AppColors.inkSoft, fontSize: 12.5),
            ),
          },
        ],
      ),
    );
  }
}
