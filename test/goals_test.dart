import 'dart:io';

import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/main.dart';
import 'package:food_tracker/providers.dart';
import 'package:food_tracker/screens/goals_note.dart';

AppDatabase _memoryDb() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

/// Opens the app with [kcal] and [protein] already eaten today.
Future<AppDatabase> _boot(
  WidgetTester tester, {
  double kcal = 1450,
  double protein = 95,
  double? kcalGoal,
  double? proteinGoal,
}) async {
  final db = _memoryDb();
  addTearDown(db.close);
  await tester.runAsync(() async {
    await db
        .into(db.logEntries)
        .insert(
          LogEntriesCompanion.insert(
            date: dayKey(logicalDay(DateTime.now())),
            slot: Slot.lunch,
            name: 'Food',
            quickKcal: Value(kcal),
            quickProtein: Value(protein),
          ),
        );
    if (kcalGoal != null || proteinGoal != null) {
      await db.saveGoals(kcal: kcalGoal, protein: proteinGoal);
    }
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const FoodTrackerApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

Finder _field(String label) => find.widgetWithText(TextField, label);

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

void main() {
  test('saving goals again replaces them', () async {
    final db = _memoryDb();
    addTearDown(db.close);
    expect(await db.watchGoals().first, isNull);
    await db.saveGoals(kcal: 2000, protein: 140);
    await db.saveGoals(kcal: 1800);
    final goals = await db.watchGoals().first;
    expect(goals!.kcal, 1800);
    expect(goals.protein, isNull);
    expect(await db.select(db.dailyGoals).get(), hasLength(1));
  });

  test('upgrading a v5 database keeps the log and can store goals', () async {
    final dir = await Directory.systemTemp.createTemp('food_tracker_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/db.sqlite');
    final old = AppDatabase(NativeDatabase(file));
    await old
        .into(old.logEntries)
        .insert(
          LogEntriesCompanion.insert(
            date: '2026-12-28',
            slot: Slot.lunch,
            name: 'Soup',
            quickKcal: const Value(300),
          ),
        );
    await old.customStatement('DROP TABLE daily_goals');
    await old.customStatement('PRAGMA user_version = 5');
    await old.close();

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    expect((await db.watchDay('2026-12-28').first).single.entry.name, 'Soup');
    await db.saveGoals(kcal: 2000);
    expect((await db.watchGoals().first)!.kcal, 2000);
  });

  testWidgets('set goals, then clear them', (tester) async {
    await _boot(tester);
    expect(find.text('95 g protein'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.tap(find.text('Set goals'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Calories, kcal'), '2000');
    await tester.enterText(_field('Protein, g'), '140');
    await _save(tester);
    expect(find.text('1450 / 2000 kcal'), findsOneWidget);
    expect(find.text('550 left'), findsOneWidget);
    expect(find.text('95 / 140 g protein'), findsOneWidget);
    expect(find.text('45 g left'), findsOneWidget);
    expect(find.text('Set goals'), findsNothing);
    final bars = tester.widgetList<LinearProgressIndicator>(
      find.byType(LinearProgressIndicator),
    );
    expect(bars.first.value, closeTo(0.725, 0.001));

    // The note opens the same dialog, filled in.
    await tester.tap(find.text('550 left'));
    await tester.pumpAndSettle();
    expect(find.text('2000'), findsOneWidget);
    await tester.enterText(_field('Calories, kcal'), '');
    await tester.enterText(_field('Protein, g'), '');
    await _save(tester);
    expect(find.text('95 g protein'), findsOneWidget);
    expect(find.text('Set goals'), findsOneWidget);
  });

  testWidgets('going over is neutral and protein is reached', (tester) async {
    await _boot(
      tester,
      kcal: 2120,
      protein: 150,
      kcalGoal: 2000,
      proteinGoal: 140,
    );
    expect(find.text('120 over'), findsOneWidget);
    expect(find.text('Goal reached'), findsOneWidget);
    final context = tester.element(find.text('120 over'));
    expect(
      tester.widget<Text>(find.text('120 over')).style?.color,
      isNot(Theme.of(context).colorScheme.error),
    );
  });

  testWidgets('with one goal the other nutrient shows its total', (
    tester,
  ) async {
    await _boot(tester, proteinGoal: 140);
    expect(find.text('1450 kcal'), findsOneWidget);
    expect(find.text('45 g left'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('eaten and left add up to the goal shown', (tester) async {
    await _boot(tester, kcal: 1450.5, protein: 94.5, kcalGoal: 2000);
    expect(find.text('1451 / 2000 kcal'), findsOneWidget);
    expect(find.text('549 left'), findsOneWidget);
  });

  testWidgets('zero and text are refused', (tester) async {
    final db = await _boot(tester);
    await tester.tap(find.text('Set goals'));
    await tester.pumpAndSettle();
    await tester.enterText(_field('Calories, kcal'), '0');
    await tester.enterText(_field('Protein, g'), 'lots');
    await _save(tester);
    expect(
      find.text('Enter a number of 1 or more, or leave empty'),
      findsNWidgets(2),
    );
    expect(
      await tester.runAsync(() => db.select(db.dailyGoals).get()),
      isEmpty,
    );
  });

  testWidgets('the note fits a narrow phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final db = _memoryDb();
    addTearDown(db.close);
    await tester.runAsync(() => db.saveGoals(kcal: 2000, protein: 140));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: const MaterialApp(
          home: Scaffold(body: GoalsNote(total: Nutr(1450, 95))),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('550 left'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
