import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../data/database.dart';
import 'meal_reminder_schedule.dart';
import 'notifications.dart';

/// Keeps the queued meal reminders in step with the log and the settings.
class MealReminderService {
  /// Updates run one at a time, in order.
  Future<void> _queue = Future.value();

  /// The first update re-queues everything, in case Android dropped the
  /// alarms (a force stop does) or the time zone changed. Later ones only
  /// touch what differs.
  bool _first = true;

  Future<void> update({
    required List<MealReminder> settings,
    required Set<(String, Slot)> logged,
  }) => _queue = _queue
      .catchError((_) {})
      .then((_) => _update(settings: settings, logged: logged));

  Future<void> _update({
    required List<MealReminder> settings,
    required Set<(String, Slot)> logged,
  }) async {
    final wanted = {
      for (final t in upcomingMealReminders(
        now: DateTime.now(),
        settings: settings,
        logged: logged,
      ))
        t.id: t,
    };
    final pending = {
      for (final p in await notifications.pendingNotificationRequests())
        if (MealReminderTarget.isMealId(p.id)) p.id: p.payload,
    };

    // Logged meals are cancelled even if not pending: theirs may be showing.
    final unwanted = {
      ...pending.keys.where((id) => !wanted.containsKey(id)),
      for (final (day, slot) in logged) MealReminderTarget.idFor(day, slot),
    };
    for (final id in unwanted) {
      await notifications.cancel(id: id);
    }

    final exact =
        await androidNotifications?.canScheduleExactNotifications() ?? false;
    for (final t in wanted.values) {
      if (!_first && pending[t.id] == t.payload) continue;
      await notifications.zonedSchedule(
        id: t.id,
        title: 'Log your ${t.slot.name}',
        body: "You haven't added ${t.slot.name} yet.",
        scheduledDate: tz.TZDateTime(
          tz.local,
          t.time.year,
          t.time.month,
          t.time.day,
          t.time.hour,
          t.time.minute,
        ),
        notificationDetails: _details,
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        payload: t.payload,
      );
    }
    _first = false;
  }

  /// Clears a reminder the user dismissed inside the app.
  Future<void> dismiss(String day, Slot slot) =>
      notifications.cancel(id: MealReminderTarget.idFor(day, slot));

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'meal_reminders',
      'Meal reminders',
      channelDescription: "Reminders for meals you haven't logged",
      importance: Importance.max,
      priority: Priority.max,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      // Keeps the banner up until it's dismissed, and opens the reminder
      // behind the lock screen when the phone is locked.
      fullScreenIntent: true,
    ),
  );
}
