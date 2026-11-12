/// Build-time settings. Override with --dart-define, e.g.
/// `flutter run --dart-define=API_URL=http://192.168.1.10:4000/api`
class AppConfig {
  AppConfig._();

  static const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://valor-api.nodeteam.site/api');
}
