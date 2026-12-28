import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/reminders/meal_reminder_schedule.dart';

void main() {
  List<MealReminderTarget> upcoming(
    DateTime now, {
    Iterable<MealReminder> saved = const [],
    Set<(String, Slot)> logged = const {},
    int days = 1,
  }) => upcomingMealReminders(
    now: now,
    settings: effectiveMealReminders(saved),
    logged: logged,
    days: days,
  );

  test('defaults are 9:00, 13:00 and 21:00, with no snack', () {
    final t = upcoming(DateTime(2026, 12, 27, 8));
    expect(t.map((t) => (t.slot, t.time)), [
      (Slot.breakfast, DateTime(2026, 12, 27, 9)),
      (Slot.lunch, DateTime(2026, 12, 27, 13)),
      (Slot.dinner, DateTime(2026, 12, 27, 21)),
    ]);
  });

  test('skips times that passed and meals already logged', () {
    final t = upcoming(
      DateTime(2026, 12, 27, 9),
      logged: {('2026-12-27', Slot.lunch)},
      days: 2,
    );
    expect(t.map((t) => (dayKey(t.day), t.slot)), [
      ('2026-12-27', Slot.dinner),
      ('2026-12-28', Slot.breakfast),
      ('2026-12-28', Slot.lunch),
      ('2026-12-28', Slot.dinner),
    ]);
  });

  test('uses saved times and leaves out disabled meals', () {
    final t = upcoming(
      DateTime(2026, 12, 27, 5),
      saved: const [
        MealReminder(slot: Slot.breakfast, minutes: 450, enabled: true),
        MealReminder(slot: Slot.dinner, minutes: 1260, enabled: false),
      ],
    );
    expect(t.map((t) => t.time), [
      DateTime(2026, 12, 27, 7, 30),
      DateTime(2026, 12, 27, 13),
    ]);
  });

  test('a time before 3am belongs to the day before', () {
    const late = [
      MealReminder(slot: Slot.breakfast, minutes: 540, enabled: false),
      MealReminder(slot: Slot.lunch, minutes: 780, enabled: false),
      MealReminder(slot: Slot.dinner, minutes: 60, enabled: true),
    ];
    // At 00:30 on the 28th it's still the 27th's dinner that is due.
    final t = upcoming(DateTime(2026, 12, 28, 0, 30), saved: late).single;
    expect(dayKey(t.day), '2026-12-27');
    expect(t.time, DateTime(2026, 12, 28, 1));
  });

  test('ids are unique, clear of weight ids, and match idFor', () {
    final all = upcoming(DateTime(2026, 12, 27, 5), days: 30);
    expect(all.map((t) => t.id).toSet(), hasLength(90));
    expect(all.every((t) => MealReminderTarget.isMealId(t.id)), isTrue);
    expect(MealReminderTarget.isMealId(59), isFalse);
    expect(
      all.first.id,
      MealReminderTarget.idFor('2026-12-27', Slot.breakfast),
    );
  });

  test('payload round-trips; other payloads are ignored', () {
    final t = upcoming(DateTime(2026, 12, 27, 5)).first;
    expect(MealReminderTarget.parse(t.payload), ('2026-12-27', Slot.breakfast));
    expect(MealReminderTarget.parse('weight'), isNull);
    expect(MealReminderTarget.parse('meal|x|lunch|9:0'), isNull);
  });
}
