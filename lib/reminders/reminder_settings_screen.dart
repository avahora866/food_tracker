import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../providers.dart';
import 'notifications.dart';

/// Time and on/off for each meal's reminder.
class ReminderSettingsScreen extends ConsumerStatefulWidget {
  const ReminderSettingsScreen({super.key});

  @override
  ConsumerState<ReminderSettingsScreen> createState() =>
      _ReminderSettingsState();
}

class _ReminderSettingsState extends ConsumerState<ReminderSettingsScreen>
    with WidgetsBindingObserver {
  bool _allowed = true;
  bool _canStay = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Both are changed in Android's settings, so look again on return.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkPermissions();
  }

  Future<void> _checkPermissions() async {
    try {
      final allowed =
          await androidNotifications?.areNotificationsEnabled() ?? true;
      final canStay = await PhoneScreen.canStayOnScreen();
      if (!mounted) return;
      setState(() {
        _allowed = allowed;
        _canStay = canStay;
      });
    } catch (e) {
      debugPrint('Failed to check notification permissions: $e');
    }
  }

  Future<void> _pickTime(MealReminder r) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: r.minutes ~/ 60, minute: r.minutes % 60),
    );
    if (t == null) return;
    await ref
        .read(databaseProvider)
        .saveMealReminder(r.copyWith(minutes: t.hour * 60 + t.minute));
  }

  @override
  Widget build(BuildContext context) {
    final reminders = ref.watch(mealRemindersProvider).value ?? [];
    return Scaffold(
      appBar: AppBar(title: const Text('Meal reminders')),
      body: ListView(
        children: [
          if (!_allowed)
            ListTile(
              leading: const Icon(Icons.notifications_off_outlined),
              title: const Text('Notifications are turned off'),
              subtitle: const Text('Tap to allow them in Android settings'),
              onTap: () => androidNotifications?.openAppNotificationSettings(),
            )
          else if (!_canStay)
            ListTile(
              leading: const Icon(Icons.warning_amber),
              title: const Text("Reminders can't stay on screen"),
              subtitle: const Text(
                'Tap to allow full-screen notifications in Android settings',
              ),
              onTap: () =>
                  androidNotifications?.requestFullScreenIntentPermission(),
            ),
          for (final r in reminders)
            ListTile(
              title: Text(r.slot.label),
              subtitle: Text(
                TimeOfDay(
                  hour: r.minutes ~/ 60,
                  minute: r.minutes % 60,
                ).format(context),
              ),
              onTap: () => _pickTime(r),
              trailing: Switch(
                value: r.enabled,
                onChanged: (on) => ref
                    .read(databaseProvider)
                    .saveMealReminder(r.copyWith(enabled: on)),
              ),
            ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              "You're only reminded about meals you haven't logged. "
              'Tap a meal to change its time.',
            ),
          ),
        ],
      ),
    );
  }
}
