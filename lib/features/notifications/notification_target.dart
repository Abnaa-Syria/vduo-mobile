import 'dart:convert';

/// Where tapping a notification leads: a route (with an optional `extra`), or a shell tab.
typedef NotificationTarget = ({String? route, Object? extra, int? tab});

/// Shared by the notification centre and push notifications. `data` is the notification's
/// data; from a push every value arrives as a string, so JSON objects are decoded first.
NotificationTarget? notificationTarget(String type, Map<String, dynamic> raw) {
  final d = decodePushData(raw);
  // Gift notifications carry the gift: open "You received a gift" (design 28).
  if (type == 'GIFT_RECEIVED' && d['gift'] is Map) return (route: '/gifts/received', extra: d, tab: null);
  if (d['rematchId'] != null) return (route: '/rematches/${d['rematchId']}', extra: null, tab: null);
  if (d['battleId'] != null) return (route: '/battles/${d['battleId']}', extra: null, tab: null);
  if (d['ticketId'] != null) return (route: '/entries/${d['ticketId']}', extra: null, tab: null);
  if (type == 'BADGE_EARNED' || type == 'FRIEND_JOINED' || type == 'GIFT_RECEIVED') return (route: null, extra: null, tab: 4);
  return null;
}

/// FCM data values are strings: turn JSON objects/arrays and numbers back into values.
Map<String, dynamic> decodePushData(Map<String, dynamic> raw) {
  return raw.map((k, v) {
    if (v is! String) return MapEntry(k, v);
    final s = v.trim();
    if (s.startsWith('{') || s.startsWith('[')) {
      try {
        return MapEntry(k, jsonDecode(s));
      } catch (_) {}
    }
    return MapEntry(k, num.tryParse(s) ?? v);
  });
}
