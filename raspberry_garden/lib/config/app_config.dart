abstract final class AppConfig {
  static const String baseUrl = 'https://goddessutarea-production.up.railway.app';

  /// ビルド時に --dart-define=APP_API_KEY=... で渡す。
  static const String apiKey = String.fromEnvironment('APP_API_KEY');
}
