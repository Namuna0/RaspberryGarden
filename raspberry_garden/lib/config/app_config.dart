abstract final class AppConfig {
  /// ビルド時に --dart-define=APP_BASE_URL=... で変えられる（動作確認用）。
  static const String baseUrl = String.fromEnvironment('APP_BASE_URL', defaultValue: 'https://goddessutarea-production.up.railway.app');

  /// ビルド時に --dart-define=APP_API_KEY=... で渡せる。渡さなければ 'API_TEST' を使う。
  static const String apiKey = String.fromEnvironment('APP_API_KEY', defaultValue: 'API_TEST');
}
