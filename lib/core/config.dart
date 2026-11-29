/// Build-time settings. Override with --dart-define, e.g.
/// `flutter run --dart-define=API_URL=http://192.168.1.10:4000/api`
class AppConfig {
  AppConfig._();

  static const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'https://api.vduo.net/api');

  /// The site Bunny's CDN accepts requests from ("allowed referrers" on the video library).
  static const siteUrl = 'https://vduo.net/';

  /// Headers for media URLs: Bunny's CDN (*.b-cdn.net) refuses requests without our referrer.
  static Map<String, String> mediaHeaders(String url) => url.contains('.b-cdn.net') ? const {'Referer': siteUrl} : const {};
}
