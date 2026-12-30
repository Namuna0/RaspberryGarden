import 'dart:async';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/character_growth.dart';
import '../models/farm_record.dart';
import '../models/farm_status.dart';
import '../models/farm_work.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/adventure/adventure_log_panel.dart';
import '../widgets/adventure/area_parts.dart';
import '../widgets/adventure/log_slide_page.dart';
import '../widgets/battle/battle_controls.dart';
import '../widgets/character/sheet_parts.dart';
import '../widgets/farm/farm_record_card.dart';
import '../widgets/farm/farm_work_card.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';

/// 農地の画面。農地を1か所ずつ、冒険の画面と同じ並びで見せる（季節・天候・エリア効果・説明・借地契約）。
/// 季節と天候は Bot が毎日発表したものを読むだけで、アプリでは振らない。
class FarmPage extends StatefulWidget {
  const FarmPage({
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
  State<FarmPage> createState() => _FarmPageState();
}

class _FarmPageState extends State<FarmPage> {
  FarmStatus? _status;

  /// 自分の農地。未ログイン・読めなかったときは null（[_ownError] に理由）。
  OwnFarms? _own;
  String _ownError = '';

  /// 契約・作業を送っているあいだ。
  bool _running = false;
  String? _error;
  bool _loading = false;

  /// 見ている農地の名前（選ぶまでは、いちばん上の農地）。
  String? _selected;

  /// ログの画面を出しているか。
  bool _logMode = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant FarmPage oldWidget) {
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
      final (status, _) = await (widget.session.farm.status(), _loadOwn()).wait;
      if (mounted) setState(() => _status = status);
    } on ParallelWaitError<
      (FarmStatus?, void),
      (AsyncError?, AsyncError?)
    > catch (e) {
      final error = e.errors.$1?.error;
      debugPrint('farm load error: $error');
      if (mounted) {
        setState(
          () => _error = error is ApiException ? error.message : '通信できませんでした',
        );
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      debugPrint('farm load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// 自分の農地を読む。読めなくても、農地の説明は見せる。
  Future<void> _loadOwn() async {
    OwnFarms? own;
    var error = '';
    try {
      own = await widget.session.farm.mine(me: widget.session.userId);
      error = own.message;
    } on ApiException catch (e) {
      error = e.statusCode == 409 ? 'ログインすると、自分の農地が見られます。' : e.message;
    } catch (e) {
      debugPrint('own farm load error: $e');
      error = '自分の農地を読めませんでした。';
    }
    if (!mounted) return;
    setState(() {
      _own = own;
      _ownError = error;
    });
  }

  /// 納屋を借りる。元に戻せないので確かめてから送り、結果を必ず窓で見せる。
  Future<void> _lease(
    FarmArea farm,
    ({String name, String condition}) lease,
  ) async {
    if (_running) return;
    final old = _own?.of(farm.name)?.record.barn ?? '';
    final ok = await confirmAction(
      context,
      title: '借地契約',
      body: [
        '${farm.name}の《${lease.name}》を借ります。',
        if (lease.condition.isNotEmpty) '条件：${lease.condition}',
        if (old.isNotEmpty) '今の《$old》は破棄され、元に戻せません。',
      ].join('\n'),
      action: '契約する',
    );
    if (!ok || !mounted) return;
    await _run(
      '借地契約',
      () => widget.session.farm.lease(
        appUserId: widget.session.userId,
        farm: farm.name,
        barn: lease.name,
      ),
    );
  }

  /// 農地の作業。条件と効果を見せ、数などを選んでもらってから送る。
  Future<void> _work(FarmArea farm, FarmWork work) async {
    if (_running) return;
    final chosen = await showFarmWorkDialog(context, work);
    if (chosen == null || !mounted) return;
    await _run(
      work.action,
      () => widget.session.farm.work(
        appUserId: widget.session.userId,
        farm: farm.name,
        work: work,
        count: chosen.count,
        feed: chosen.feed,
        reroll: chosen.reroll,
      ),
    );
  }

  /// サーバーに送り、結果を必ず窓で見せてから、自分の農地を読み直す。
  Future<void> _run(
    String title,
    Future<CharacterRunResult> Function() send,
  ) async {
    setState(() => _running = true);
    CharacterRunResult result;
    try {
      result = await send();
    } on ApiException catch (e) {
      result = CharacterRunResult(ok: false, message: e.message);
    } catch (e) {
      debugPrint('farm run error: $e');
      result = const CharacterRunResult(ok: false, message: '送信できませんでした。');
    }
    if (!mounted) return;
    setState(() => _running = false);
    await showRunResult(
      context,
      title: title,
      ok: result.ok,
      message: result.message,
      record: result.record,
    );
    if (mounted) await _loadOwn();
  }

  @override
  Widget build(BuildContext context) {
    final farm = _error == null ? _farm : null;
    final canShowLog = farm?.hasLog ?? false;
    final logMode = _logMode && canShowLog;
    return LogSlidePage(
      name: 'farm',
      logMode: logMode,
      onLogMode: _setLogMode,
      header: PageHeader(
        title: logMode ? '農地ログ' : '農地',
        icon: logMode ? Icons.receipt_long_rounded : Icons.grass_rounded,
        onMenu: widget.onOpenMenu,
      ),
      body: _body(),
      // 農地ごとに別のログ（農地のスレッド）
      log: farm != null && canShowLog
          ? AdventureLogPanel(
              key: ValueKey('farm-log-${farm.name}'),
              active: widget.active && logMode,
              load: () => widget.session.farm.log(
                me: widget.session.userId,
                farm: farm.name,
              ),
              send: (message) => widget.session.farm.send(
                message: message,
                appUserId: widget.session.userId,
                farm: farm.name,
              ),
            )
          : null,
      footer: [
        if (canShowLog)
          Row(
            children: [
              if (logMode)
                TextButton.icon(
                  onPressed: () => _setLogMode(false),
                  icon: const Icon(Icons.grass_rounded, size: 18),
                  label: const Text('農地へ'),
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.raspberry,
                  ),
                )
              else
                BattleLogButton(onTap: () => _setLogMode(true)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  '#${farm!.name}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: AppColors.inkSoft, fontSize: 11),
                ),
              ),
            ],
          ),
      ],
    );
  }

  /// 見ている農地。まだ読めていない・1つも無いときは null。
  FarmArea? get _farm {
    final farms = _status?.farms ?? const <FarmArea>[];
    for (final f in farms) {
      if (f.name == _selected) return f;
    }
    return farms.firstOrNull;
  }

  void _setLogMode(bool on) {
    if (_logMode == on || !(_farm?.hasLog ?? false)) return;
    if (!on) FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _logMode = on);
  }

  Widget _body() {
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
    final status = _status;
    if (status == null) {
      return Center(
        child: CircularProgressIndicator(color: AppColors.raspberry),
      );
    }
    final farm = _farm;
    if (farm == null) {
      return Center(child: InfoCard(text: _notices(status).join('\n')));
    }
    final season = farm.season;
    final climates = farm.categories.where((c) => c != '農地エリア');
    final notices = _notices(status);
    final own = _own?.of(farm.name);
    // 冒険の画面と同じ並び：エリアの絵・情報・説明・施設
    return RefreshIndicator(
      color: AppColors.raspberry,
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          AreaHero(
            name: farm.name,
            region: farm.region,
            mark: season == null
                ? null
                : (icon: _seasonIcon(season), label: season, filled: true),
            note: season == null || farm.weather.isEmpty
                ? ''
                : '✿ ${farm.weather}',
          ),
          const SizedBox(height: 10),
          _FarmPicker(
            farms: status.farms,
            selected: farm,
            onSelect: (f) => setState(() => _selected = f.name),
          ),
          if (notices.isNotEmpty) ...[
            const SizedBox(height: 10),
            InfoCard(text: notices.join('\n')),
          ],
          if (own != null) ...[
            const SizedBox(height: 14),
            FarmRecordCard(record: own.record, title: '自分の農地'),
            if (own.works.isNotEmpty) ...[
              const SizedBox(height: 14),
              FarmWorkCard(
                works: own.works,
                busy: _running,
                onWork: (w) => _work(farm, w),
              ),
            ],
          ] else if (_ownError.isNotEmpty) ...[
            const SizedBox(height: 10),
            InfoCard(text: _ownError),
          ],
          if (season != null) ...[
            const SizedBox(height: 14),
            AreaRulesCard(
              icon: _seasonIcon(season),
              title: '季節と天候',
              rules: [
                (name: '季節', text: season),
                (
                  name: '天候',
                  text: [
                    '${farm.weather.isEmpty ? 'なにもなし' : '《${farm.weather}》'}'
                        '${farm.roll == null ? '' : '（出目${farm.roll}）'}',
                    if (farm.effect.isNotEmpty) farm.effect,
                  ].join('\n'),
                ),
              ],
            ),
          ],
          if (climates.isNotEmpty || farm.areaEffect.isNotEmpty) ...[
            const SizedBox(height: 14),
            AreaRulesCard(
              rules: [
                if (climates.isNotEmpty)
                  (name: '気候', text: climates.join(', ')),
                if (farm.areaEffect.isNotEmpty)
                  (name: 'エリア効果', text: farm.areaEffect),
              ],
            ),
          ],
          if (farm.flavor.isNotEmpty) ...[
            const SizedBox(height: 14),
            AreaFlavorCard(text: farm.flavor),
          ],
          if (farm.leases.isNotEmpty) ...[
            const SizedBox(height: 14),
            _LeaseCard(
              leases: farm.leases,
              refusals: own?.refusals ?? const {},
              busy: _running,
              onLease: (l) => _lease(farm, l),
            ),
          ],
        ],
      ),
    );
  }

  static List<String> _notices(FarmStatus status) => [
    if (!status.hasAnnouncement)
      '季節ロールの発表は、まだありません'
    else if (!status.current)
      '今日の発表はまだです。前回の結果を出しています',
    if (!status.hasAreaData) '農地の説明は、まだ登録されていません',
  ];
}

IconData _seasonIcon(String season) => switch (season) {
  '春' => Icons.local_florist_rounded,
  '夏' => Icons.wb_sunny_rounded,
  '秋' => Icons.eco_rounded,
  _ => Icons.ac_unit_rounded,
};

/// 見る農地を選ぶ札。横に並べる。
class _FarmPicker extends StatelessWidget {
  const _FarmPicker({
    required this.farms,
    required this.selected,
    required this.onSelect,
  });

  final List<FarmArea> farms;
  final FarmArea selected;
  final ValueChanged<FarmArea> onSelect;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (final (i, f) in farms.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Semantics(
            button: true,
            selected: f == selected,
            child: GestureDetector(
              onTap: () => onSelect(f),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  gradient: f == selected ? AppColors.gradient : null,
                  color: f == selected
                      ? null
                      : Colors.white.withValues(alpha: 0.88),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.blush),
                ),
                child: Text(
                  f.name,
                  key: ValueKey('farm-${f.name}'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: f == selected ? AppColors.onAccent : AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// 借地契約の納屋と、得るための条件。冒険の画面の施設と同じ枠で並べる。
class _LeaseCard extends StatelessWidget {
  const _LeaseCard({
    required this.leases,
    required this.refusals,
    required this.busy,
    required this.onLease,
  });

  final List<({String name, String condition})> leases;

  /// 納屋ごとの、借りられない理由（借りられるなら空。自分の農地を読めていないときは何も無い）。
  final Map<String, String> refusals;
  final bool busy;
  final ValueChanged<({String name, String condition})> onLease;

  @override
  Widget build(BuildContext context) => AreaCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionTitle(icon: Icons.signpost_rounded, title: '借地契約'),
        for (final l in leases) ...[
          const SizedBox(height: 8),
          AreaTile(
            icon: Icons.cottage_rounded,
            title: l.name,
            children: [
              if (l.condition.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(left: 36, top: 2),
                  child: Text(
                    l.condition,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.5,
                      color: AppColors.inkSoft,
                    ),
                  ),
                ),
              if (refusals[l.name] case final refusal?)
                Align(
                  alignment: Alignment.centerRight,
                  child: refusal.isEmpty
                      ? TextButton(
                          onPressed: busy ? null : () => onLease(l),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.raspberry,
                          ),
                          child: const Text('契約する'),
                        )
                      : Padding(
                          padding: const EdgeInsets.only(left: 36, top: 2),
                          child: Text(
                            refusal,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.raspberry,
                            ),
                          ),
                        ),
                ),
            ],
          ),
        ],
      ],
    ),
  );
}
