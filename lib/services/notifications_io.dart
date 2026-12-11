import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../l10n/strings.dart';
import 'reminder_plan.dart';

/// Local notifications on Android: scheduled on the phone, no internet needed.
class Notifier {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _exact = true;

  bool get canSchedule => true;

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  Future<void> init({void Function()? onTap}) async {
    tzdata.initializeTimeZones();
    // Times are converted to UTC instants, so the phone's zone needs no lookup.
    tz.setLocalLocation(tz.UTC);
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
      onDidReceiveNotificationResponse: (_) => onTap?.call(),
    );
  }

  Future<void> requestPermissions() async {
    try {
      await _android?.requestNotificationsPermission();
      final ok = await _android?.requestExactAlarmsPermission();
      _exact = ok ?? true;
    } catch (_) {
      _exact = false;
    }
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Reminders',
      channelDescription: 'Memo reminders',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static const _quoteDetails = NotificationDetails(
    android: AndroidNotificationDetails(
      'quote',
      'Quote of the day',
      channelDescription: 'Daily quote',
      importance: Importance.defaultImportance,
    ),
  );

  String _offsetText(int minutes, S s) {
    if (minutes == 0) return s.t('notifNow');
    final d = minutes >= 1440
        ? '${minutes ~/ 1440} ${s.fr ? 'j' : 'd'}'
        : minutes >= 60
            ? '${minutes ~/ 60} h'
            : '$minutes min';
    return s.t('notifBefore', {'d': d});
  }

  Future<void> apply(List<PlannedReminder> plan, S s) async {
    await _plugin.cancelAll();
    for (var i = 0; i < plan.length; i++) {
      final p = plan[i];
      final when = tz.TZDateTime.from(p.at.toUtc(), tz.UTC);
      final title = p.quote != null ? s.t('notifQuote') : (p.memo?.title ?? '');
      final body = p.quote ?? _offsetText(p.offset, s);
      final details = p.quote != null ? _quoteDetails : _details;
      try {
        await _schedule(i, title, body, when, details,
            _exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle);
      } on PlatformException {
        // Exact alarms refused: fall back to slightly inexact ones.
        _exact = false;
        await _schedule(i, title, body, when, details,
            AndroidScheduleMode.inexactAllowWhileIdle);
      }
    }
  }

  Future<void> _schedule(int id, String title, String body,
      tz.TZDateTime when, NotificationDetails details, AndroidScheduleMode mode) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      details,
      androidScheduleMode: mode,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }
}
