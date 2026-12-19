import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'checklist_reminders';
  static const String _channelName = 'Pengingat Checklist';
  static const String _channelDescription =
      'Notifikasi pengingat untuk card checklist dan item checklist.';

  Future<void> initialize() async {
    if (_initialized) return;
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) {
      _initialized = true;
      return;
    }

    tz.initializeTimeZones();

    const androidSettings =
        AndroidInitializationSettings('@mipmap/launcher_icon');
    const initSettings = InitializationSettings(android: androidSettings);

    await _plugin.initialize(settings: initSettings);

    if (Platform.isAndroid) {
      final androidPlugin = _plugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidPlugin?.requestNotificationsPermission();
      await androidPlugin?.requestExactAlarmsPermission();
    }

    _initialized = true;
  }

  int _idFromKey(String key) {
    return key.hashCode & 0x7FFFFFFF;
  }

  Future<void> scheduleReminder({
    required String key,
    required String title,
    required String body,
    required DateTime scheduledDateTime,
  }) async {
    await initialize();
    if (kIsWeb || !Platform.isAndroid) return;

    final notifId = _idFromKey(key);
    await _plugin.cancel(id: notifId);

    if (scheduledDateTime.isBefore(DateTime.now())) return;

    final tzDate = tz.TZDateTime.from(scheduledDateTime, tz.local);

    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      importance: Importance.high,
      priority: Priority.high,
    );

    const details = NotificationDetails(android: androidDetails);

    await _plugin.zonedSchedule(
      id: notifId,
      title: title,
      body: body,
      scheduledDate: tzDate,
      notificationDetails: details,
      androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
    );
  }

  Future<void> cancelReminder(String key) async {
    await initialize();
    if (kIsWeb || !Platform.isAndroid) return;
    await _plugin.cancel(id: _idFromKey(key));
  }
}
