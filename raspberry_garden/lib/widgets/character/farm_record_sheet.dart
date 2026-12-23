import 'package:flutter/material.dart';

import '../../api/api_client.dart';
import '../../models/character_growth.dart';
import '../../models/farm_record.dart';
import '../../session/app_session.dart';
import '../../theme/app_theme.dart';
import '../battle/battle_controls.dart';
import 'sheet_parts.dart';

/// 農地1か所の記録を書き直す窓。記録はサーバーが ?set farm で行い、結果を必ず窓で見せる。
/// できたら窓を閉じて true を返す。できなかったときは、書いた内容を残したまま直せる。
class FarmRecordSheet extends StatefulWidget {
  const FarmRecordSheet({
    super.key,
    required this.session,
    required this.record,
  });

  final AppSession session;
  final FarmRecord record;

  @override
  State<FarmRecordSheet> createState() => _FarmRecordSheetState();
}

class _FarmRecordSheetState extends State<FarmRecordSheet> {
  late final _barn = TextEditingController(text: widget.record.barn);
  late final _placed = TextEditingController(text: widget.record.placed);
  late final _lot = TextEditingController(text: widget.record.lot);
  late final _crop = TextEditingController(text: widget.record.crop);
  late final _crops = TextEditingController(text: widget.record.crops);
  late final _pasture = TextEditingController(text: widget.record.pasture);
  late final _livestock = TextEditingController(text: widget.record.livestock);
  bool _sending = false;

  @override
  void dispose() {
    for (final c in [
      _barn,
      _placed,
      _lot,
      _crop,
      _crops,
      _pasture,
      _livestock,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _sending = true);
    CharacterRunResult result;
    try {
      result = await widget.session.character.saveFarmRecord(
        appUserId: widget.session.userId,
        record: FarmRecord(
          name: widget.record.name,
          barn: _barn.text.trim(),
          placed: _placed.text.trim(),
          lot: _lot.text.trim(),
          crop: _crop.text.trim(),
          crops: _crops.text.trim(),
          pasture: _pasture.text.trim(),
          livestock: _livestock.text.trim(),
        ),
      );
    } on ApiException catch (e) {
      result = CharacterRunResult(ok: false, message: e.message);
    } catch (e) {
      debugPrint('farm record save error: $e');
      result = const CharacterRunResult(ok: false, message: '送信できませんでした。');
    }
    if (!mounted) return;
    setState(() => _sending = false);
    await showRunResult(
      context,
      title: '農地記録',
      ok: result.ok,
      message: result.message,
      record: result.record,
    );
    if (mounted && result.ok) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => SheetShell(
    title: widget.record.name,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _field('納屋', _barn, '納屋の名前'),
        _field('設置アイテム', _placed, 'プランター×2, …', lines: 2),
        _field('敷地', _lot, '使っている数/全体（例：2/2）'),
        _field('栽培スペース', _crop, '使っている数/全体（例：6/6）'),
        _field('栽培しているもの', _crops, '1行に1つ（例：ソワンカの種×6）', lines: 3),
        _field('養牧スペース', _pasture, '使っている数/全体（例：1/4）'),
        _field('繋養しているもの', _livestock, '1行に1つ（名前×数）', lines: 3),
        Text('所有品や所持金は変わりません。全部を空にすると、この農地の記録を消します。', style: sheetHint),
        const SizedBox(height: 12),
        BattlePillButton(
          label: _sending ? '記録しています…' : '記録する',
          style: 'primary',
          onTap: _sending ? null : _save,
        ),
      ],
    ),
  );

  Widget _field(
    String label,
    TextEditingController controller,
    String hint, {
    int lines = 1,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          label,
          style: TextStyle(
            color: AppColors.raspberry,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        TextField(
          key: ValueKey('farm-record-$label'),
          controller: controller,
          enabled: !_sending,
          minLines: 1,
          maxLines: lines,
          style: TextStyle(color: AppColors.ink, fontSize: 14),
          decoration: sheetField(hint),
        ),
      ],
    ),
  );
}
