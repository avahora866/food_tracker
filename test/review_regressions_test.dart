import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/providers.dart';
import 'package:food_tracker/screens/meals_screen.dart';
import 'package:food_tracker/screens/today_screen.dart';
import 'package:food_tracker/weight/weight_screen.dart';

AppDatabase _memDb() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Widget _app(AppDatabase db, Widget home) => ProviderScope(
  overrides: [databaseProvider.overrideWithValue(db)],
  child: MaterialApp(home: home),
);

Finder _dialogField(int i) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
    .at(i);

void main() {
  testWidgets('coming back to the app after 3am moves Today to the new day', (
    tester,
  ) async {
    final db = _memDb();
    addTearDown(db.close);
    var now = DateTime(2026, 11, 23, 22);
    await tester.pumpWidget(_app(db, TodayScreen(now: () => now)));
    await tester.pumpAndSettle();

    // The app sits in the background overnight.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime(2026, 11, 24, 8);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Today'), findsOneWidget);
    await tester.tap(find.byTooltip('Add to Breakfast'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick add'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Toast');
    await tester.enterText(_dialogField(1), '200');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final entries = await tester.runAsync(() => db.select(db.logEntries).get());
    expect(entries!.single.date, '2026-11-24');
  });

  testWidgets('renaming a meal and going back asks before discarding', (
    tester,
  ) async {
    final db = _memDb();
    addTearDown(db.close);
    await tester.runAsync(() async {
      final oats = await db.saveIngredient(
        IngredientsCompanion.insert(
          name: 'Oats',
          unit: Unit.g,
          refAmount: 100,
          refKcal: 389,
        ),
      );
      await db.saveRecipe(name: 'Oatmeal', lines: [(oats, 30)]);
    });
    await tester.pumpWidget(_app(db, const MealsScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oatmeal'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'Porridge');
    await tester.pump();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Save changes?'), findsOneWidget);
  });

  testWidgets('a weight that is not a real number is rejected', (tester) async {
    final db = _memDb();
    addTearDown(db.close);
    await tester.pumpWidget(_app(db, const WeightScreen()));
    await tester.pumpAndSettle();

    for (final bad in ['NaN', 'Infinity']) {
      await tester.tap(find.text('Log weight'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), bad);
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(find.text('Enter a valid weight'), findsOneWidget, reason: bad);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
    }
    expect(await tester.runAsync(() => db.watchWeights().first), isEmpty);
  });

  testWidgets('a copy with no ingredients is not saved as a meal', (
    tester,
  ) async {
    final db = _memDb();
    addTearDown(db.close);
    await tester.runAsync(() async {
      final oats = await db.saveIngredient(
        IngredientsCompanion.insert(
          name: 'Oats',
          unit: Unit.g,
          refAmount: 100,
          refKcal: 389,
          refProtein: const Value(13),
        ),
      );
      final r = await db.saveRecipe(name: 'Oatmeal', lines: [(oats, 30)]);
      await db.addRecipeToDay(
        r,
        dayKey(logicalDay(DateTime.now())),
        Slot.breakfast,
      );
    });
    await tester.pumpWidget(_app(db, const TodayScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oatmeal'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PopupMenuButton<VoidCallback>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save as recipe'));
    await tester.pumpAndSettle();

    expect(find.text('Add at least one ingredient'), findsOneWidget);
    expect(find.text('Save as new meal'), findsNothing);
    expect(
      await tester.runAsync(() => db.select(db.recipes).get()),
      hasLength(1),
    );
  });
}
