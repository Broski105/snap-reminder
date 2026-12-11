import 'package:home_widget/home_widget.dart';

import '../models/memo.dart';

/// Android-only features.
class PlatformBridge {
  static bool get isWeb => false;
  static bool get isIos => false;

  /// Not needed on Android: reminders are scheduled by the app itself.
  static Future<void> addToCalendar(Memo m) async {}

  /// Refreshes the home screen widget (quote of the day + urgent count).
  static Future<void> updateWidget({required String quote, required int urgent, String? next}) async {
    try {
      await HomeWidget.saveWidgetData<String>('quote', quote);
      await HomeWidget.saveWidgetData<int>('urgent', urgent);
      await HomeWidget.saveWidgetData<String>('next', next ?? '');
      await HomeWidget.updateWidget(
        name: 'MemoWidgetProvider',
        androidName: 'MemoWidgetProvider',
      );
    } catch (_) {
      // No widget placed yet: nothing to update.
    }
  }
}
