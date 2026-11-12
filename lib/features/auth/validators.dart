/// Client-side checks that mirror the API rules (src/modules/auth/auth.schemas.ts).
class Validators {
  Validators._();

  static final _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final _username = RegExp(r'^[A-Za-z0-9_]+$');

  static String? email(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'Enter your email';
    if (!_email.hasMatch(v)) return 'Enter a valid email';
    return null;
  }

  static String? username(String value) {
    final v = value.trim();
    if (v.isEmpty) return 'Choose a username';
    if (v.length < 3) return 'At least 3 characters';
    if (v.length > 20) return 'At most 20 characters';
    if (!_username.hasMatch(v)) return 'Letters, numbers and underscores only';
    return null;
  }

  static String? newPassword(String value) {
    if (value.isEmpty) return 'Choose a password';
    if (value.length < 8) return 'At least 8 characters';
    return null;
  }
}
