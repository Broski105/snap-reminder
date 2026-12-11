import 'dart:js_interop';

import 'package:web/web.dart' as web;

import '../models/memo.dart';
import 'ics.dart';

/// Browser-only features.
class PlatformBridge {
  static bool get isWeb => true;

  /// True on iPhone and iPad, where the web app relies on the Calendar.
  static bool get isIos {
    final ua = web.window.navigator.userAgent.toLowerCase();
    return ua.contains('iphone') || ua.contains('ipad');
  }

  /// Opens the memo as a calendar event; iOS offers "Add to Calendar".
  static Future<void> addToCalendar(Memo m) async {
    final blob = web.Blob(
      [Ics.event(m).toJS].toJS,
      web.BlobPropertyBag(type: 'text/calendar'),
    );
    final url = web.URL.createObjectURL(blob);
    // No "download" attribute: Safari then opens the event in its
    // "Add to Calendar" sheet instead of saving a file.
    final a = web.document.createElement('a') as web.HTMLAnchorElement
      ..href = url
      ..target = '_blank';
    web.document.body?.append(a);
    a.click();
    a.remove();
    Future.delayed(const Duration(seconds: 5), () => web.URL.revokeObjectURL(url));
  }

  /// Home screen widgets do not exist on the web.
  static Future<void> updateWidget({required String quote, required int urgent, String? next}) async {}
}
