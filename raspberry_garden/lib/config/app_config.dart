abstract final class AppConfig {
  static const String baseUrl = 'https://goddessutarea-production.up.railway.app';

  /// ビルド時に --dart-define=APP_API_KEY=... で渡せる。渡さなければ 'API_TEST' を使う。
  static const String apiKey = String.fromEnvironment('APP_API_KEY', defaultValue: 'API_TEST');
}
