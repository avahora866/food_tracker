import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/main.dart';
import 'package:food_tracker/providers.dart';

AppDatabase _memDb() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Future<AppDatabase> _boot(
  WidgetTester tester, {
  Future<void> Function(AppDatabase db)? seed,
}) async {
  final db = _memDb();
  addTearDown(db.close);
  if (seed != null) await tester.runAsync(() => seed(db));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const FoodTrackerApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Future<void> _seedOats(AppDatabase db) async {
  await db.saveIngredient(
    IngredientsCompanion.insert(
      name: 'Oats',
      unit: Unit.g,
      refAmount: 100,
      refKcal: 389,
      refProtein: const Value(13),
    ),
  );
}

Finder _dialogField(int i) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
    .at(i);

void main() {
  testWidgets('a new meal made from the add sheet is logged to that slot', (
    tester,
  ) async {
    final db = await _boot(tester, seed: _seedOats);
    await tester.tap(find.byTooltip('Add to Breakfast'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Porridge');
    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oats'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '50');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final entries = await tester.runAsync(() => db.select(db.logEntries).get());
    expect(entries!.single.name, 'Porridge');
    expect(entries.single.slot, Slot.breakfast);
    // Back on the day page, not left inside the sheet.
    expect(find.text('New meal'), findsNothing);
    expect(find.text('~195 kcal · ~7 g'), findsWidgets);
  });

  testWidgets('a meal with no ingredients and no calories is not saved', (
    tester,
  ) async {
    final db = await _boot(tester);
    await tester.tap(find.byTooltip('My meals'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Empty');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('Enter the calories or add an ingredient'),
      findsOneWidget,
    );
    expect(await tester.runAsync(() => db.select(db.recipes).get()), isEmpty);
  });

  testWidgets('leaving the meal editor with changes asks before discarding', (
    tester,
  ) async {
    final db = await _boot(tester, seed: _seedOats);
    await tester.tap(find.byTooltip('My meals'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Porridge');
    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oats'));
    await tester.pumpAndSettle();

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Save changes?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(find.text('My meals'), findsOneWidget);
    final lines = await tester.runAsync(() => db.select(db.recipeLines).get());
    expect(lines!.single.amount, 100);
  });

  testWidgets('saving a meal twice in a row creates it once', (tester) async {
    final db = await _boot(tester, seed: _seedOats);
    await tester.tap(find.byTooltip('My meals'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Porridge');
    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oats'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.tap(find.text('Save'), warnIfMissed: false);
    await tester.pumpAndSettle();

    expect(
      await tester.runAsync(() => db.select(db.recipes).get()),
      hasLength(1),
    );
    // Only the editor closed: still on My meals.
    expect(find.text('My meals'), findsOneWidget);
  });

  testWidgets('an ingredient created while picking is added straight away', (
    tester,
  ) async {
    final db = await _boot(tester);
    await tester.tap(find.byTooltip('My meals'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Porridge');
    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New ingredient'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Oats');
    await tester.enterText(_dialogField(2), '389');
    await tester.enterText(_dialogField(3), '13');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // Back in the meal editor with the new ingredient as a line.
    expect(find.text('New meal'), findsOneWidget);
    expect(find.text('Oats'), findsOneWidget);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final lines = await tester.runAsync(() => db.select(db.recipeLines).get());
    expect(lines, hasLength(1));
  });

  testWidgets('an incomplete ingredient says what is missing', (tester) async {
    final db = await _boot(tester);
    await tester.tap(find.byTooltip('My meals'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ingredients'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New ingredient'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Oats');
    await tester.enterText(_dialogField(2), '389 kcal');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a number'), findsOneWidget);
    expect(
      await tester.runAsync(() => db.select(db.ingredients).get()),
      isEmpty,
    );
  });

  testWidgets('an incomplete quick add says what is missing', (tester) async {
    await _boot(tester);
    await tester.tap(find.byTooltip('Add to Lunch'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick add'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'Sandwich');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a number'), findsOneWidget);
  });
}
