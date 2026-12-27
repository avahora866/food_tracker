import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../data/database.dart';

/// Waiting after unlocking the phone: add the meal or dismiss the reminder.
class MealReminderScreen extends StatelessWidget {
  const MealReminderScreen({
    super.key,
    required this.day,
    required this.slot,
    required this.today,
    required this.onAdd,
    required this.onDismiss,
  });

  static const routeName = 'meal-reminder';

  /// Logical day the reminder was for ("yyyy-MM-dd").
  final String day;
  final Slot slot;
  final DateTime today;
  final VoidCallback onAdd;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Spacer(),
              const Icon(Icons.restaurant, size: 48),
              const SizedBox(height: 16),
              Text(
                'Log your ${slot.name}',
                style: text.headlineMedium,
                textAlign: TextAlign.center,
              ),
              if (day != dayKey(today)) ...[
                const SizedBox(height: 8),
                Text(
                  'For ${DateFormat('EEEE d MMMM').format(DateTime.parse(day))}',
                  style: text.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ],
              const Spacer(),
              FilledButton(onPressed: onAdd, child: const Text('Add meal')),
              const SizedBox(height: 8),
              TextButton(onPressed: onDismiss, child: const Text('Dismiss')),
            ],
          ),
        ),
      ),
    );
  }
}
