import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/auth/auth_controller.dart';
import 'valor_tokens.dart';

/// The app-wide theme. Starts on VALOR Night, then switches to the player's applied theme
/// (remembered on the device so the next launch opens in it straight away).
final appThemeProvider = NotifierProvider<AppThemeController, ValorTokens>(AppThemeController.new);

class AppThemeController extends Notifier<ValorTokens> {
  String? _slug;

  /// The applied theme's slug (null = VALOR Night default).
  String? get slug => _slug;

  @override
  ValorTokens build() {
    _restore();
    return ValorTokens.night;
  }

  Future<void> _restore() async {
    final saved = await ref.read(sessionStorageProvider).theme();
    if (saved == null) return;
    try {
      _set(jsonDecode(saved) as Map<String, dynamic>, persist: false);
    } catch (_) {}
  }

  /// [theme] is a cosmetic THEME as the API returns it: {slug, metadata: {appearance, tokens}}.
  void apply(Map<String, dynamic>? theme) => _set(theme, persist: true);

  void reset() => _set(null, persist: true);

  void _set(Map<String, dynamic>? theme, {required bool persist}) {
    final meta = (theme?['metadata'] as Map?)?.cast<String, dynamic>();
    final tokens = (meta?['tokens'] as Map?)?.cast<String, dynamic>();
    final slug = theme?['slug'] as String?;
    if (slug == _slug && tokens != null) return;
    _slug = tokens == null ? null : slug;
    state = tokens == null ? ValorTokens.night : ValorTokens.fromJson(tokens, appearance: (meta?['appearance'] as String?) ?? 'dark');
    if (persist) {
      ref.read(sessionStorageProvider).saveTheme(tokens == null ? null : jsonEncode({'slug': slug, 'metadata': meta}));
    }
  }
}
