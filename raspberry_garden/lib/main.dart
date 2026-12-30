import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'config/app_config.dart';
import 'pages/splash_page.dart';
import 'services/app_user_service.dart';
import 'services/beta_test_switch.dart';
import 'services/title_music.dart';
import 'session/app_session.dart';
import 'theme/app_theme.dart';
import 'widgets/keyboard_space.dart';
import 'widgets/ripple_trail.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 利用者 ID は起動時に一度だけ読む（各画面で待たなくてよいようにする）。
  final session = AppSession(
    api: ApiClient(baseUrl: AppConfig.baseUrl, apiKey: AppConfig.apiKey),
    userId: await AppUserService.getOrCreateAppUserId(),
  );
  // 前に選んだスキン（見た目）を読む
  await AppSkins.load();
  // βテストスイッチ（ステータスなどを自由に編集できるか）
  await BetaTestSwitch.load();

  runApp(RaspberryGardenApp(session: session));
}

class RaspberryGardenApp extends StatelessWidget {
  const RaspberryGardenApp({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    // メニューの下のアイコンでスキン（見た目）を変えると、全体を描き直す
    return AppSkinScope(
      builder: (context) => MaterialApp(
        title: 'Raspberry Garden',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light,
        // PC でも、マウスでつかんで（スマホと同じように）スクロールできるようにする
        scrollBehavior: const MaterialScrollBehavior().copyWith(
          dragDevices: PointerDeviceKind.values.toSet(),
        ),
        // どの画面でも、触った瞬間、そこから花の粒が散る（窓や下からの窓の上にも出る）
        builder: (context, child) => LeftoverKeyboard(
          child: RippleTrail(child: child ?? const SizedBox.shrink()),
        ),
        home: SplashPage(session: session, music: TitleMusic.new),
      ),
    );
  }
}
