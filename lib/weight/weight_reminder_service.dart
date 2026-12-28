import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../reminders/notifications.dart';
import 'reminder_schedule.dart';

/// Schedules the monthly "log your weight" local notifications.
class WeightReminderService {
  WeightReminderService._();
  static final instance = WeightReminderService._();

  static const payload = 'weight';
  static const _channelId = 'weight_reminders';

  /// Replaces all pending weight reminders based on the dates weight was
  /// measured. Always queues the same ids (0 to [reminderCount] - 1), and
  /// scheduling an id again replaces it, so nothing needs cancelling.
  Future<void> reschedule(Iterable<DateTime> measuredOn) async {
    final now = DateTime.now();
    final days = upcomingReminderDays(
      now: now,
      measuredThisMonth: hasMeasurementForMonth(measuredOn, now),
    );

    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        'Weight reminders',
        channelDescription: 'Monthly reminder to log your weight',
      ),
    );

    for (final (i, d) in days.indexed) {
      await notifications.zonedSchedule(
        id: i,
        title: 'Time to weigh in',
        body: "You haven't logged your weight for this month yet.",
        scheduledDate: tz.TZDateTime(tz.local, d.year, d.month, d.day, d.hour),
        notificationDetails: details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: payload,
      );
    }
  }
}
