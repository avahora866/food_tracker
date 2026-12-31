import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'data/database.dart';
import 'reminders/meal_reminder_schedule.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

/// Entries for one logical day, keyed by "yyyy-MM-dd".
final dayProvider = StreamProvider.autoDispose.family<List<EntryView>, String>(
  (ref, day) => ref.watch(databaseProvider).watchDay(day),
);

final recipesProvider = StreamProvider<List<RecipeSummary>>(
  (ref) => ref.watch(databaseProvider).watchRecipes(),
);

final ingredientsProvider = StreamProvider<List<Ingredient>>(
  (ref) => ref.watch(databaseProvider).watchIngredients(),
);

/// Weight measurements, newest first.
final weightsProvider = StreamProvider<List<WeightEntry>>(
  (ref) => ref.watch(databaseProvider).watchWeights(),
);

/// Daily calorie and protein goals; null until first set.
final goalsProvider = StreamProvider<Goals?>(
  (ref) => ref.watch(databaseProvider).watchGoals(),
);

/// Reminder settings for every meal that can have one.
final mealRemindersProvider = StreamProvider<List<MealReminder>>(
  (ref) => ref
      .watch(databaseProvider)
      .watchMealReminders()
      .map(effectiveMealReminders),
);

/// Meals logged since a week ago. Older reminders aren't worth tracking.
final loggedSlotsProvider = StreamProvider<Set<(String, Slot)>>((ref) {
  final today = logicalDay(DateTime.now());
  final from = DateTime(today.year, today.month, today.day - 7);
  return ref.watch(databaseProvider).watchLoggedSlots(dayKey(from));
});
