import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Public legal pages on vduo.net (store reviewers check that they are reachable in the app).
abstract final class LegalLinks {
  static const privacy = 'https://vduo.net/privacy/';
  static const terms = 'https://vduo.net/terms/';
  static const childSafety = 'https://vduo.net/child-safety/';
}

/// Opens a legal page in an in-app browser sheet; a snackbar if it can't be opened.
Future<void> openLegal(BuildContext context, String url) async {
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.inAppBrowserView);
  if (!ok && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Couldn’t open $url')));
  }
}
