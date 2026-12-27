import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../providers.dart';
import '../screens/add_meal_sheet.dart';
import '../weight/weight_navigation.dart';
import '../weight/weight_reminder_service.dart';
import 'meal_reminder_schedule.dart';
import 'meal_reminder_screen.dart';
import 'meal_reminder_service.dart';
import 'notifications.dart';

final _meals = MealReminderService();

/// Sets up notifications, then keeps the weight and meal reminders scheduled
/// as the data they depend on changes.
Future<void> startReminders(ProviderContainer container) async {
  try {
    await initNotifications(onOpen: _open);
  } catch (e, s) {
    debugPrint('Failed to set up notifications: $e\n$s');
    return;
  }
  startWeightReminders(container);

  Future<void> update() async {
    final settings = container.read(mealRemindersProvider).value;
    final logged = container.read(loggedSlotsProvider).value;
    if (settings == null || logged == null) return;
    try {
      await _meals.update(settings: settings, logged: logged);
    } catch (e, s) {
      debugPrint('Failed to schedule meal reminders: $e\n$s');
    }
  }

  container.listen(mealRemindersProvider, (_, _) => update());
  container.listen(loggedSlotsProvider, (_, _) => update());
  await update();
}

Future<void> _open(String payload) async {
  if (payload == WeightReminderService.payload) return openWeightScreen();
  final meal = MealReminderTarget.parse(payload);
  if (meal == null) return;
  final (day, slot) = meal;
  openMealReminder(
    day,
    slot,
    openedByItself: await PhoneScreen.openedWhileLocked(),
    onDismiss: () => _meals.dismiss(day, slot),
  );
}

/// A tapped reminder for today goes straight to adding the meal. One that
/// Android opened by itself, or from an earlier day, asks first.
///
/// Goes on top of whatever is open, so unsaved edits aren't lost.
void openMealReminder(
  String day,
  Slot slot, {
  required bool openedByItself,
  required Future<void> Function() onDismiss,
  DateTime? now,
}) {
  final nav = navigatorKey.currentState;
  if (nav == null) return;
  // Only the newest reminder is worth showing.
  nav.popUntil((r) => r.settings.name != MealReminderScreen.routeName);
  final today = logicalDay(now ?? DateTime.now());
  if (!openedByItself && day == dayKey(today)) {
    showAddMealSheet(nav.context, day: day, slot: slot);
    return;
  }
  nav.push(
    MaterialPageRoute<void>(
      settings: const RouteSettings(name: MealReminderScreen.routeName),
      builder: (_) => MealReminderScreen(
        day: day,
        slot: slot,
        today: today,
        onAdd: () async {
          await onDismiss();
          if (!nav.mounted) return;
          nav.pop();
          await showAddMealSheet(nav.context, day: day, slot: slot);
        },
        onDismiss: () async {
          await onDismiss();
          nav.pop();
          if (openedByItself) await PhoneScreen.leaveApp();
        },
      ),
    ),
  );
}
