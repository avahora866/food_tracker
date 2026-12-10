import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'weight_reminder_service.dart';
import 'weight_screen.dart';

/// Lets a tapped reminder notification open the weight screen.
final navigatorKey = GlobalKey<NavigatorState>();

/// Initialises reminder notifications and reschedules them whenever the
/// weight table changes (including once on startup).
Future<void> startWeightReminders(ProviderContainer container) async {
  final reminders = WeightReminderService.instance;
  try {
    await reminders.init(onOpen: openWeightScreen);
  } catch (e, s) {
    debugPrint('Failed to set up weight reminders: $e\n$s');
    return;
  }
  container.listen(weightsProvider, (_, next) async {
    final weights = next.value;
    if (weights == null) return;
    try {
      await reminders.reschedule(weights.map((w) => w.date));
    } catch (e, s) {
      debugPrint('Failed to schedule weight reminders: $e\n$s');
    }
  }, fireImmediately: true);
}

/// Opens the weight screen on top of the home screen.
void openWeightScreen() {
  final nav = navigatorKey.currentState;
  if (nav == null) return;
  nav.popUntil((route) => route.isFirst);
  nav.push(MaterialPageRoute<void>(builder: (_) => const WeightScreen()));
}
