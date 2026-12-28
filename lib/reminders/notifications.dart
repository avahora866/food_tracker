import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// The one plugin instance, shared by the weight and meal reminders.
final notifications = FlutterLocalNotificationsPlugin();

AndroidFlutterLocalNotificationsPlugin? get androidNotifications =>
    notifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();

/// Sets up the plugin and asks for notification permission.
///
/// [onOpen] gets the payload of each notification that opens the app,
/// including the one that launched it.
Future<void> initNotifications({
  required void Function(String payload) onOpen,
}) async {
  tz.initializeTimeZones();
  final local = await FlutterTimezone.getLocalTimezone();
  tz.setLocalLocation(tz.getLocation(local.identifier));

  void open(NotificationResponse? r) {
    final payload = r?.payload;
    if (payload != null) onOpen(payload);
  }

  await notifications.initialize(
    settings: const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ),
    onDidReceiveNotificationResponse: open,
  );
  await androidNotifications?.requestNotificationsPermission();

  final launch = await notifications.getNotificationAppLaunchDetails();
  if (launch?.didNotificationLaunchApp == true) {
    open(launch?.notificationResponse);
  }
}

/// Things only MainActivity can answer or do.
abstract final class PhoneScreen {
  static const _channel = MethodChannel('food_tracker/screen');

  /// Whether the phone was locked when the app was last opened, i.e. Android
  /// opened a reminder by itself rather than the user tapping it.
  static Future<bool> openedWhileLocked() async =>
      await _channel.invokeMethod<bool>('openedWhileLocked') ?? false;

  /// Whether reminders may stay on screen and open behind the lock screen.
  static Future<bool> canStayOnScreen() async =>
      await _channel.invokeMethod<bool>('canUseFullScreenIntent') ?? true;

  /// Puts the app away without closing it.
  static Future<void> leaveApp() => _channel.invokeMethod('moveToBack');
}
