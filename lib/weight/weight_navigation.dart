import 'package:flutter/material.dart';

import 'weight_reminder_service.dart';
import 'weight_repository.dart';
import 'weight_screen.dart';

/// Lets a tapped reminder notification open the weight screen.
final navigatorKey = GlobalKey<NavigatorState>();
final weightRepository = WeightRepository();

/// Initialises reminder notifications and schedules them from saved entries.
Future<void> setUpWeightReminders() async {
  try {
    final reminders = WeightReminderService.instance;
    await reminders.init(onOpen: openWeightScreen);
    await reminders.reschedule(await weightRepository.load());
  } catch (e, s) {
    debugPrint('Failed to set up weight reminders: $e\n$s');
  }
}

/// Opens the weight screen on top of the home screen.
void openWeightScreen() {
  final nav = navigatorKey.currentState;
  if (nav == null) return;
  nav.popUntil((route) => route.isFirst);
  nav.push(
    MaterialPageRoute<void>(
      builder: (_) => WeightScreen(
        repository: weightRepository,
        onChanged: WeightReminderService.instance.reschedule,
      ),
    ),
  );
}
