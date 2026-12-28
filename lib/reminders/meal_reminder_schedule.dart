import '../data/database.dart';

/// Meals that can have a reminder, with their default times.
const defaultMealReminders = [
  MealReminder(slot: Slot.breakfast, minutes: 9 * 60, enabled: true),
  MealReminder(slot: Slot.lunch, minutes: 13 * 60, enabled: true),
  MealReminder(slot: Slot.dinner, minutes: 21 * 60, enabled: true),
];

/// The saved settings, with defaults for meals that were never changed.
List<MealReminder> effectiveMealReminders(Iterable<MealReminder> saved) => [
  for (final d in defaultMealReminders)
    saved.where((s) => s.slot == d.slot).firstOrNull ?? d,
];

/// How many days of reminders to keep queued. Topped up whenever the app
/// starts or something is logged.
const mealReminderDays = 30;

/// A reminder for one meal on one logical day.
class MealReminderTarget {
  const MealReminderTarget(this.day, this.slot, this.time);

  /// Logical day the meal belongs to (see [logicalDay]).
  final DateTime day;
  final Slot slot;

  /// When to remind, local time.
  final DateTime time;

  static const _firstId = 100000;

  static bool isMealId(int id) => id >= _firstId;

  /// Stable per day and meal, and clear of the weight reminders' ids (0-59).
  int get id => idFor(dayKey(day), slot);

  static int idFor(String day, Slot slot) {
    final date = DateTime.parse(day);
    final days =
        DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
        Duration.millisecondsPerDay;
    return _firstId + days * Slot.values.length + slot.index;
  }

  /// Includes the time, so a changed time shows up as a different payload.
  String get payload =>
      'meal|${dayKey(day)}|${slot.name}|${time.hour}:${time.minute}';

  /// The day key and meal in [payload], or null if it isn't a meal reminder.
  static (String day, Slot slot)? parse(String payload) {
    final parts = payload.split('|');
    if (parts.length != 4 || parts[0] != 'meal') return null;
    final slot = Slot.values.asNameMap()[parts[2]];
    if (slot == null || DateTime.tryParse(parts[1]) == null) return null;
    return (parts[1], slot);
  }
}

/// Every reminder still to come: enabled meals, not logged yet, over the next
/// [days] logical days.
List<MealReminderTarget> upcomingMealReminders({
  required DateTime now,
  required Iterable<MealReminder> settings,
  required Set<(String, Slot)> logged,
  int days = mealReminderDays,
}) {
  final today = logicalDay(now);
  return [
    for (var i = 0; i < days; i++)
      for (final s in settings)
        if (s.enabled)
          if (_target(today, i, s) case final t
              when t.time.isAfter(now) &&
                  !logged.contains((dayKey(t.day), t.slot)))
            t,
  ];
}

MealReminderTarget _target(DateTime today, int offset, MealReminder s) {
  final hour = s.minutes ~/ 60;
  final day = DateTime(today.year, today.month, today.day + offset);
  // Before 3am still belongs to the day before. Built from components so DST
  // changes don't shift the time.
  final date = day.day + (hour < 3 ? 1 : 0);
  return MealReminderTarget(
    day,
    s.slot,
    DateTime(day.year, day.month, date, hour, s.minutes % 60),
  );
}
