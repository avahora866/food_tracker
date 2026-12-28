import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/providers.dart';
import 'package:food_tracker/screens/meals_screen.dart';

const _day = '2026-12-27';

Future<int> _oats(AppDatabase db) => db.saveIngredient(
  IngredientsCompanion.insert(
    name: 'Oats',
    unit: Unit.g,
    refAmount: 100,
    refKcal: 389,
  ),
);

void main() {
  group('database', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<Nutr> total(int id) async => (await db.watchRecipes().first)
        .firstWhere((r) => r.recipe.id == id)
        .total;

    test('past days keep their calories when ingredients are added', () async {
      final id = await db.saveRecipe(
        name: 'Curry',
        lines: [],
        kcal: 600,
        protein: 30,
      );
      expect((await total(id)).label, '~600 kcal · ~30 g');
      final entry = await db.addRecipeToDay(id, _day, Slot.dinner);

      await db.saveRecipe(
        id: id,
        name: 'Curry',
        lines: [(await _oats(db), 100)],
        kcal: 600,
      );
      expect((await total(id)).kcal, 389);
      expect((await db.getRecipe(id)).manualKcal, isNull);

      final logged = (await db.watchDay(_day).first).single;
      expect(logged.entry.id, entry);
      expect(logged.total.label, '~600 kcal · ~30 g');
      expect(logged.edited, isFalse);
    });

    test('duplicating keeps the calories', () async {
      final id = await db.saveRecipe(name: 'Curry', lines: [], kcal: 600);
      expect((await total(await db.duplicateRecipe(id))).kcal, 600);
    });

    test('reset follows a meal that lost its ingredients', () async {
      final oats = await _oats(db);
      final id = await db.saveRecipe(name: 'Oats', lines: [(oats, 100)]);
      final entry = await db.addRecipeToDay(id, _day, Slot.lunch);
      await db.saveRecipe(id: id, name: 'Oats', lines: [], kcal: 200);
      await db.resetEntryToRecipe(entry);
      final e = (await db.watchDay(_day).first).single;
      expect(e.lines, isEmpty);
      expect(e.total.kcal, 200);
    });

    test('logged slots are reported from the given day on', () async {
      await db.addQuick('2026-12-20', Slot.lunch, name: 'a', kcal: 1);
      await db.addQuick(_day, Slot.lunch, name: 'b', kcal: 1);
      await db.addQuick(_day, Slot.lunch, name: 'c', kcal: 1);
      expect(await db.watchLoggedSlots('2026-12-21').first, {
        (_day, Slot.lunch),
      });
    });
  });

  test('upgrading a v4 database keeps meals and adds the new fields', () async {
    final dir = await Directory.systemTemp.createTemp('food_tracker_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    final old = AppDatabase(NativeDatabase(file));
    final id = await old.saveRecipe(
      name: 'Oats',
      lines: [(await _oats(old), 100)],
    );
    await old.customStatement('DROP TABLE meal_reminders');
    for (final c in ['manual_kcal', 'manual_protein']) {
      await old.customStatement('ALTER TABLE recipes DROP COLUMN $c');
    }
    await old.customStatement('PRAGMA user_version = 4');
    await old.close();

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect((await db.watchRecipes().first).single.total.kcal, 389);
    expect((await db.getRecipe(id)).manual, isNull);
    expect(await db.watchMealReminders().first, isEmpty);
  });

  testWidgets('calorie fields show only while there are no ingredients', (
    tester,
  ) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);
    await tester.runAsync(() => _oats(db));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: MealsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    final kcal = find.widgetWithText(TextField, 'kcal');

    await tester.tap(find.byTooltip('New meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Curry');
    await tester.enterText(kcal, 'lots');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Check the calories and protein'), findsOneWidget);
    await tester.enterText(kcal, '600');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('~600 kcal · ~0 g'), findsOneWidget);

    // Reopen: the value is there, and an ingredient takes over from it.
    await tester.tap(find.text('Curry'));
    await tester.pumpAndSettle();
    expect(find.text('600'), findsOneWidget);
    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Oats'));
    await tester.pumpAndSettle();
    expect(kcal, findsNothing);
    await tester.tap(find.byTooltip('Remove'));
    await tester.pumpAndSettle();
    expect(kcal, findsOneWidget);
  });
}
