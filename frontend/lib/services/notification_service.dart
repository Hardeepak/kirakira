import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const int _monthlyReminderId = 1001;
  static const int _testReminderId = 1002;
  static const int _monthlyCheckinId = 1003;
  static const int _testCheckinId = 1004;

  static const AndroidNotificationDetails _androidDetails =
      AndroidNotificationDetails(
    'kirakira_payment_reminders',
    'Monthly Financial Reminders',
    channelDescription: 'Monthly payment and budget update reminders from KiraKira AI',
    importance: Importance.high,
    priority: Priority.high,
    icon: '@mipmap/ic_launcher',
  );

  static String ordinal(int day) {
    if (day >= 11 && day <= 13) return '${day}th';
    switch (day % 10) {
      case 1:
        return '${day}st';
      case 2:
        return '${day}nd';
      case 3:
        return '${day}rd';
      default:
        return '${day}th';
    }
  }

  static Future<void> init() async {
    if (_initialized) return;
    try {
      tz.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Kuala_Lumpur'));

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const initSettings = InitializationSettings(android: androidInit);
      await _plugin.initialize(initSettings);
      _initialized = true;
    } catch (e) {
      debugPrint('NotificationService init skipped: $e');
    }
  }

  static Future<bool> requestPermission() async {
    try {
      if (!_initialized) await init();
      final androidImpl = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final granted = await androidImpl?.requestNotificationsPermission();
      return granted ?? true;
    } catch (e) {
      debugPrint('Notification permission request skipped: $e');
      return false;
    }
  }

  static tz.TZDateTime _nextMonthlyNineAm(int dayOfMonth) {
    final safeDay = dayOfMonth.clamp(1, 28);
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(tz.local, now.year, now.month, safeDay, 9, 0);
    if (scheduled.isBefore(now)) {
      final nextMonth = now.month == 12 ? 1 : now.month + 1;
      final nextYear = now.month == 12 ? now.year + 1 : now.year;
      scheduled = tz.TZDateTime(tz.local, nextYear, nextMonth, safeDay, 9, 0);
    }
    return scheduled;
  }

  static Future<bool> scheduleMonthlyPaymentReminder({
    required int dayOfMonth,
  }) async {
    try {
      if (!_initialized) await init();
      await requestPermission();
      final safeDay = dayOfMonth.clamp(1, 28);
      final scheduled = _nextMonthlyNineAm(safeDay);

      await _plugin.cancel(_monthlyReminderId);
      await _plugin.zonedSchedule(
        _monthlyReminderId,
        'KiraKira Payment Reminder',
        'Today is the ${ordinal(safeDay)}! Time to pay your monthly loans and stay on track for debt freedom.',
        scheduled,
        const NotificationDetails(android: _androidDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
      );
      return true;
    } catch (e) {
      debugPrint('Schedule monthly reminder skipped: $e');
      return false;
    }
  }

  static Future<void> cancelPaymentReminders() async {
    try {
      if (!_initialized) return;
      await _plugin.cancel(_monthlyReminderId);
    } catch (e) {
      debugPrint('Cancel reminder skipped: $e');
    }
  }

  static Future<bool> showInstantTestReminder({
    required int dayOfMonth,
  }) async {
    try {
      if (!_initialized) await init();
      await requestPermission();
      final safeDay = dayOfMonth.clamp(1, 28);
      await _plugin.show(
        _testReminderId,
        'KiraKira Payment Reminder',
        'Monthly payment alerts are active for the ${ordinal(safeDay)} of every month at 9:00 AM.',
        const NotificationDetails(android: _androidDetails),
      );
      return true;
    } catch (e) {
      debugPrint('Show test notification skipped: $e');
      return false;
    }
  }

  static Future<bool> scheduleMonthlyCheckinReminder({
    required int dayOfMonth,
  }) async {
    try {
      if (!_initialized) await init();
      await requestPermission();
      final safeDay = dayOfMonth.clamp(1, 28);
      final scheduled = _nextMonthlyNineAm(safeDay);

      await _plugin.cancel(_monthlyCheckinId);
      await _plugin.zonedSchedule(
        _monthlyCheckinId,
        'KiraKira Monthly Check-In',
        'New month update! Open KiraKira to log this month\'s income & expenses for your fresh AI plan.',
        scheduled,
        const NotificationDetails(android: _androidDetails),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation:
            UILocalNotificationDateInterpretation.absoluteTime,
        matchDateTimeComponents: DateTimeComponents.dayOfMonthAndTime,
      );
      return true;
    } catch (e) {
      debugPrint('Schedule check-in reminder skipped: $e');
      return false;
    }
  }

  static Future<void> cancelCheckinReminders() async {
    try {
      if (!_initialized) return;
      await _plugin.cancel(_monthlyCheckinId);
    } catch (e) {
      debugPrint('Cancel check-in reminder skipped: $e');
    }
  }

  static Future<bool> showInstantTestCheckinReminder({
    required int dayOfMonth,
  }) async {
    try {
      if (!_initialized) await init();
      await requestPermission();
      final safeDay = dayOfMonth.clamp(1, 28);
      await _plugin.show(
        _testCheckinId,
        'KiraKira Monthly Check-In',
        'Monthly check-in alerts are active for the ${ordinal(safeDay)} of every month at 9:00 AM.',
        const NotificationDetails(android: _androidDetails),
      );
      return true;
    } catch (e) {
      debugPrint('Show test check-in notification skipped: $e');
      return false;
    }
  }
}
