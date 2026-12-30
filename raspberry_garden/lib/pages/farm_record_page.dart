import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../models/farm_record.dart';
import '../session/app_session.dart';
import '../theme/app_theme.dart';
import '../widgets/character/character_login_form.dart';
import '../widgets/farm/farm_record_card.dart';
import '../widgets/garden_page.dart';
import '../widgets/info_card.dart';
import '../widgets/page_header.dart';

/// キャラクター記録の「農地記録」。農地ごとに、納屋・設置アイテム・敷地・栽培スペース・養牧スペースを見せる。
/// 記録は農地の画面での行動でサーバーが付けるもので、ここでは見るだけ（自由に書き換えられない）。
class FarmRecordPage extends StatefulWidget {
  const FarmRecordPage({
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
  State<FarmRecordPage> createState() => _FarmRecordPageState();
}

class _FarmRecordPageState extends State<FarmRecordPage> {
  FarmRecords? _records;
  String? _error;
  bool _needsLogin = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(covariant FarmRecordPage oldWidget) {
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
      final records = await widget.session.character.farmRecords(
        me: widget.session.userId,
      );
      if (!mounted) return;
      setState(() {
        _records = records;
        _needsLogin = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _needsLogin = e.statusCode == 409;
        _error = e.message;
      });
    } catch (e) {
      debugPrint('farm record load error: $e');
      if (mounted) setState(() => _error = '通信できませんでした');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
    final records = _records;
    if (records == null) {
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
          if (records.message.isNotEmpty) ...[
            InfoCard(text: records.message),
            const SizedBox(height: 12),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            decoration: glassCard(radius: 18, opacity: 0.94),
            child: Row(
              children: [
                Icon(
                  Icons.person_rounded,
                  size: 18,
                  color: AppColors.raspberry.withValues(alpha: 0.8),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    records.name,
                    style: TextStyle(
                      color: AppColors.ink,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          for (final farm in records.farms) ...[
            const SizedBox(height: 12),
            FarmRecordCard(record: farm),
          ],
        ],
      ),
    );
  }
}
