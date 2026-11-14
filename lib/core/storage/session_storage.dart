import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the session tokens and small first-run flags in the device's secure storage.
class SessionStorage {
  SessionStorage([FlutterSecureStorage? storage]) : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  static const _access = 'access_token';
  static const _refresh = 'refresh_token';
  static const _onboardingSeen = 'onboarding_seen';

  String? _accessCache;

  Future<String?> accessToken() async => _accessCache ??= await _storage.read(key: _access);
  Future<String?> refreshToken() => _storage.read(key: _refresh);

  Future<void> saveTokens({required String access, required String refresh}) async {
    _accessCache = access;
    await _storage.write(key: _access, value: access);
    await _storage.write(key: _refresh, value: refresh);
  }

  Future<void> clearTokens() async {
    _accessCache = null;
    await _storage.delete(key: _access);
    await _storage.delete(key: _refresh);
  }

  static const _theme = 'app_theme';

  /// The applied app theme (JSON), so the next launch opens in it right away.
  Future<String?> theme() => _storage.read(key: _theme);
  Future<void> saveTheme(String? json) => json == null ? _storage.delete(key: _theme) : _storage.write(key: _theme, value: json);

  Future<bool> onboardingSeen() async => (await _storage.read(key: _onboardingSeen)) == '1';
  Future<void> markOnboardingSeen() => _storage.write(key: _onboardingSeen, value: '1');
}
