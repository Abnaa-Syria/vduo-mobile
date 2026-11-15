import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart';
import '../../core/storage/session_storage.dart';
import '../../core/push/push_controller.dart';

class AppUser {
  const AppUser({required this.id, required this.username, required this.email, this.avatarUrl, this.popularity = 0, this.referralCode});

  final String id;
  final String username;
  final String email;
  final String? avatarUrl;
  final int popularity;
  final String? referralCode;

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        username: json['username'] as String,
        email: json['email'] as String,
        avatarUrl: json['avatarUrl'] as String?,
        popularity: (json['popularity'] as num?)?.toInt() ?? 0,
        referralCode: json['referralCode'] as String?,
      );
}

enum AuthStatus { loading, onboarding, signedOut, signedIn }

/// Shown once right after sign-up (Figma 00i / 00i1).
typedef AccountWelcome = ({String referral, String? inviter, int points});

class AuthState {
  const AuthState(this.status, {this.user, this.expired = false, this.welcome});

  final AuthStatus status;
  final AppUser? user;

  /// Set after sign-up until the player taps "Start exploring".
  final AccountWelcome? welcome;

  /// True when the session ended by itself (refresh token expired or revoked).
  final bool expired;
}

final sessionStorageProvider = Provider<SessionStorage>((ref) => SessionStorage());

final apiClientProvider = Provider<ApiClient>((ref) {
  return ApiClient(
    ref.watch(sessionStorageProvider),
    onSessionExpired: () => ref.read(authProvider.notifier).sessionExpired(),
  );
});

final authProvider = NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  SessionStorage get _storage => ref.read(sessionStorageProvider);
  ApiClient get _api => ref.read(apiClientProvider);

  @override
  AuthState build() {
    _bootstrap();
    return const AuthState(AuthStatus.loading);
  }

  Future<void> _bootstrap() async {
    // Keep the splash on screen briefly, as in the design.
    final minSplash = Future<void>.delayed(const Duration(milliseconds: 1400));
    AuthState next;
    if (await _storage.refreshToken() != null) {
      try {
        final me = await _api.get<Map<String, dynamic>>('/v1/me');
        next = AuthState(AuthStatus.signedIn, user: AppUser.fromJson(me));
      } on ApiException catch (e) {
        // Only an explicit rejection (401/403) ends the session. Offline, a timeout or a server
        // error (e.g. 502 while the API restarts) keeps it; the profile loads later.
        if (e.status != 401 && e.status != 403) {
          next = const AuthState(AuthStatus.signedIn);
        } else {
          await _storage.clearTokens();
          // The saved session was rejected (expired or revoked): say so on the login screen.
          next = const AuthState(AuthStatus.signedOut, expired: true);
        }
      }
    } else {
      next = AuthState(await _storage.onboardingSeen() ? AuthStatus.signedOut : AuthStatus.onboarding);
    }
    await minSplash;
    state = next;
  }

  Future<void> completeOnboarding() async {
    await _storage.markOnboardingSeen();
    state = const AuthState(AuthStatus.signedOut);
  }

  Future<void> _signIn(Map<String, dynamic> data) async {
    final tokens = data['tokens'] as Map<String, dynamic>;
    await _storage.saveTokens(access: tokens['accessToken'] as String, refresh: tokens['refreshToken'] as String);
    await _storage.markOnboardingSeen();
    state = AuthState(AuthStatus.signedIn, user: AppUser.fromJson(data['user'] as Map<String, dynamic>));
  }

  Future<void> login(String email, String password) async {
    final data = await _api.post<Map<String, dynamic>>('/v1/auth/login', body: {'email': email, 'password': password}, auth: false);
    await _signIn(data);
  }

  /// Returns the referral result: APPLIED, INVALID or NONE.
  Future<String> register({required String username, required String email, required String password, String? referralCode}) async {
    final data = await _api.post<Map<String, dynamic>>(
      '/v1/auth/register',
      body: {'username': username, 'email': email, 'password': password, if (referralCode != null && referralCode.isNotEmpty) 'referralCode': referralCode},
      auth: false,
    );
    await _signIn(data);
    final referral = '${data['referral'] ?? 'NONE'}';
    // Show "You're in" before Home (00i / 00i1 — or a plain welcome when no invite was used).
    state = AuthState(AuthStatus.signedIn, user: state.user, welcome: (referral: referral, inviter: data['inviter'] as String?, points: (data['referralPoints'] as num?)?.toInt() ?? 0));
    return referral;
  }

  void finishWelcome() => state = AuthState(AuthStatus.signedIn, user: state.user);

  Future<void> forgotPassword(String email) => _api.post<Map<String, dynamic>>('/v1/auth/forgot-password', body: {'email': email}, auth: false);

  Future<void> logout() async {
    // While still signed in: stop pushes to this phone for the player who is leaving.
    await ref.read(pushProvider).unregister();
    final refresh = await _storage.refreshToken();
    if (refresh != null) {
      try {
        await _api.post<Map<String, dynamic>>('/v1/auth/logout', body: {'refreshToken': refresh}, auth: false);
      } catch (_) {
        // Signing out locally is enough if the server can't be reached.
      }
    }
    await _storage.clearTokens();
    state = const AuthState(AuthStatus.signedOut);
  }

  Future<void> sessionExpired() async {
    // A request that was still in flight when the player signed out comes back 401: that is not
    // an expired session, so don't show "Session ended" after a normal sign-out.
    if (state.status != AuthStatus.signedIn) return;
    await _storage.clearTokens();
    state = const AuthState(AuthStatus.signedOut, expired: true);
  }

  Future<void> refreshProfile() async {
    final me = await _api.get<Map<String, dynamic>>('/v1/me');
    state = AuthState(AuthStatus.signedIn, user: AppUser.fromJson(me));
  }
}
