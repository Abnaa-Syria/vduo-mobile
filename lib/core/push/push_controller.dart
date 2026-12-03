import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/router.dart';
import '../../data/providers.dart';
import '../../features/auth/auth_controller.dart';
import '../../features/notifications/notification_target.dart';
import '../../ui/vduo_widgets.dart';

/// Push notifications (Firebase Cloud Messaging).
///
/// - Registers this phone's token with the API while a player is signed in (`POST /v1/me/devices`)
///   and removes it on sign-out, so pushes follow whoever is signed in on the phone.
/// - Opening a push goes to the same place as tapping it in the notification centre.
/// - In the foreground the system shows nothing, so the bell count refreshes and a toast appears.
final pushProvider = Provider<PushController>((ref) => PushController(ref));

class PushController {
  PushController(this._ref);

  final Ref _ref;
  bool _ready = false;
  String? _registeredToken;
  RemoteMessage? _pendingOpen;

  bool _started = false;

  /// Call at startup (repeat calls are ignored). Safe when Firebase isn't configured (push stays off).
  Future<void> init() async {
    if (_started) return;
    _started = true;
    if (!Platform.isAndroid && !Platform.isIOS) return;
    try {
      await Firebase.initializeApp();
    } catch (e) {
      debugPrint('Push off: Firebase not configured ($e)');
      return;
    }
    _ready = true;
    final messaging = FirebaseMessaging.instance;
    FirebaseMessaging.onMessage.listen(_onForeground);
    FirebaseMessaging.onMessageOpenedApp.listen(_open);
    // ignore: deprecated_member_use — registration tokens, which the API's firebase-admin sends to.
    messaging.onTokenRefresh.listen((_) => syncWithAuth());
    // The app was launched by tapping a push: open it once a player is signed in.
    _pendingOpen = await messaging.getInitialMessage();
    await syncWithAuth();
  }

  /// Registers (signed in) or forgets (signed out) this phone. Called whenever auth changes.
  Future<void> syncWithAuth() async {
    if (!_ready) return;
    final auth = _ref.read(authProvider);
    if (auth.status != AuthStatus.signedIn) {
      _registeredToken = null;
      return;
    }
    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission();
      if (settings.authorizationStatus == AuthorizationStatus.denied) return;
      // ignore: deprecated_member_use — see onTokenRefresh above.
      final token = await messaging.getToken();
      if (token == null || token == _registeredToken) return;
      await _ref.read(apiClientProvider).post<Map<String, dynamic>>('/v1/me/devices', body: {'token': token, 'platform': Platform.isIOS ? 'ios' : 'android'});
      _registeredToken = token;
    } catch (e) {
      debugPrint('Push registration failed: $e');
    }
    final pending = _pendingOpen;
    if (pending != null && auth.welcome == null) {
      _pendingOpen = null;
      // Let the router settle on Home first.
      Future<void>.delayed(const Duration(milliseconds: 400), () => _open(pending));
    }
  }

  /// Before signing out: stop pushes to this phone for the player who is leaving.
  Future<void> unregister() async {
    if (!_ready) return;
    try {
      // ignore: deprecated_member_use
      final token = _registeredToken ?? await FirebaseMessaging.instance.getToken();
      if (token != null) await _ref.read(apiClientProvider).delete<Map<String, dynamic>>('/v1/me/devices', body: {'token': token});
    } catch (_) {
      // Signing out locally is enough; the server drops dead tokens on the next send.
    }
    _registeredToken = null;
  }

  void _onForeground(RemoteMessage m) {
    _ref.invalidate(unreadCountProvider);
    _ref.invalidate(notificationsProvider);
    final context = _ref.read(routerProvider).routerDelegate.navigatorKey.currentContext;
    final title = m.notification?.title;
    if (context != null && context.mounted && title != null) showVduoToast(context, title);
  }

  void _open(RemoteMessage m) {
    if (_ref.read(authProvider).status != AuthStatus.signedIn) {
      _pendingOpen = m;
      return;
    }
    // Opening the push counts as reading it (as tapping it in the notification centre does).
    final id = m.data['notificationId'];
    if (id is String) {
      _ref.read(apiClientProvider).post<Map<String, dynamic>>('/v1/notifications/read', body: {'ids': [id]}).then((_) {
        _ref.invalidate(unreadCountProvider);
        _ref.invalidate(notificationsProvider);
      }, onError: (_) {});
    }
    final router = _ref.read(routerProvider);
    final target = notificationTarget('${m.data['type'] ?? ''}', Map<String, dynamic>.from(m.data));
    if (target == null) {
      router.push('/notifications');
    } else if (target.tab != null) {
      _ref.read(shellTabProvider.notifier).go(target.tab!);
      router.go('/');
    } else {
      if (target.route == '/gifts/received') _ref.invalidate(myProfileProvider);
      router.push(target.route!, extra: target.extra);
    }
  }
}
