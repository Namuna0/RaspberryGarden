import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'config/app_config.dart';
import 'pages/splash_page.dart';
import 'services/app_user_service.dart';
import 'session/app_session.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 利用者 ID は起動時に一度だけ読む（各画面で待たなくてよいようにする）。
  final session = AppSession(
    api: ApiClient(baseUrl: AppConfig.baseUrl, apiKey: AppConfig.apiKey),
    userId: await AppUserService.getOrCreateAppUserId(),
  );

  runApp(RaspberryGardenApp(session: session));
}

class RaspberryGardenApp extends StatelessWidget {
  const RaspberryGardenApp({super.key, required this.session});

  final AppSession session;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Raspberry Garden',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: SplashPage(session: session),
    );
  }
}
