import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'reminders/reminder_navigation.dart';
import 'screens/today_screen.dart';
import 'weight/weight_navigation.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final container = ProviderContainer();
  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const FoodTrackerApp(),
    ),
  );
  await startReminders(container);
}

class FoodTrackerApp extends StatelessWidget {
  const FoodTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness b) => ThemeData(
      colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal, brightness: b),
      visualDensity: VisualDensity.compact,
    );
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Food Tracker',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: const TodayScreen(),
    );
  }
}
