import 'package:drift/drift.dart' show DatabaseConnection, Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/main.dart';
import 'package:food_tracker/providers.dart';

const _day = '2026-11-23';

AppDatabase _memDb() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

Future<int> _ingredient(
  AppDatabase db,
  String name,
  Unit unit,
  double kcal,
  double protein,
) => db.saveIngredient(
  IngredientsCompanion.insert(
    name: name,
    unit: unit,
    refAmount: unit.defaultRefAmount,
    refKcal: kcal,
    refProtein: Value(protein),
  ),
);

/// Boots the app with egg, toast and butter, and opens the ingredients screen
/// for Breakfast.
Future<AppDatabase> _openBreakfast(WidgetTester tester) async {
  final db = _memDb();
  addTearDown(db.close);
  await tester.runAsync(() async {
    await _ingredient(db, 'Egg', Unit.piece, 78, 6);
    await _ingredient(db, 'Toast', Unit.piece, 80, 3);
    await _ingredient(db, 'Butter', Unit.g, 717, 1);
  });
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const FoodTrackerApp(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byTooltip('Add to Breakfast'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Add ingredients'));
  await tester.pumpAndSettle();
  return db;
}

Future<void> _pick(WidgetTester tester, String name, String amount) async {
  await tester.tap(find.text('Add ingredient'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pumpAndSettle();
  // The newest ingredient's amount is the last field on the screen.
  await tester.enterText(find.byType(TextField).last, amount);
  await tester.pumpAndSettle();
}

Future<List<LogEntry>> _entries(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(() => db.select(db.logEntries).get()))!;

void main() {
  group('database', () {
    late AppDatabase db;
    setUp(() => db = _memDb());
    tearDown(() => db.close());

    test('several ingredients are logged as one unedited entry', () async {
      final egg = await _ingredient(db, 'Egg', Unit.piece, 78, 6);
      final butter = await _ingredient(db, 'Butter', Unit.g, 717, 1);
      await db.addIngredientsToDay(
        [(egg, 4), (butter, 10)],
        _day,
        Slot.breakfast,
        name: 'Omelette',
      );
      final view = (await db.watchDay(_day).first).single;
      expect(view.entry.name, 'Omelette');
      expect(view.entry.slot, Slot.breakfast);
      expect(view.edited, isFalse);
      expect(view.lines.map((l) => l.amount), [4, 10]);
      expect(view.total.kcal, closeTo(383.7, 1e-6)); // 4 × 78 + 71.7
      expect(await db.select(db.recipes).get(), isEmpty);
    });

    test('every logged ingredient moves up the recents', () async {
      final egg = await _ingredient(db, 'Egg', Unit.piece, 78, 6);
      final butter = await _ingredient(db, 'Butter', Unit.g, 717, 1);
      final toast = await _ingredient(db, 'Toast', Unit.piece, 80, 3);
      final now = DateTime(2026, 11, 23, 9);
      await db.addIngredientsToDay(
        [(egg, 4), (butter, 10)],
        _day,
        Slot.breakfast,
        now: now,
      );
      final used = {
        for (final i in await db.select(db.ingredients).get())
          i.id: i.lastUsedAt,
      };
      expect(used, {egg: now, butter: now, toast: null});
    });

    test('without a name, each ingredient is named once', () async {
      final egg = await _ingredient(db, 'Egg', Unit.piece, 78, 6);
      final toast = await _ingredient(db, 'Toast', Unit.piece, 80, 3);
      await db.addIngredientsToDay(
        [(egg, 4), (toast, 1), (egg, 1)],
        _day,
        Slot.breakfast,
      );
      final view = (await db.watchDay(_day).first).single;
      expect(view.entry.name, 'Egg, Toast');
      expect(view.lines, hasLength(3));
    });
  });

  testWidgets('4 eggs and a toast are logged as one breakfast entry', (
    tester,
  ) async {
    final db = await _openBreakfast(tester);
    await _pick(tester, 'Egg', '4');
    await _pick(tester, 'Toast', '1');
    expect(find.text('~392 kcal · ~27 g'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();

    final entry = (await _entries(tester, db)).single;
    expect(entry.name, 'Egg, Toast');
    expect(entry.slot, Slot.breakfast);
    // Back on the day page, with the sheet closed.
    expect(find.text('Add ingredients'), findsNothing);
    expect(find.text('Egg, Toast'), findsOneWidget);
    expect(find.text('~392'), findsOneWidget);
    expect(find.text('~27 g protein'), findsOneWidget);
  });

  testWidgets('a typed name and a weighed ingredient are kept', (tester) async {
    final db = await _openBreakfast(tester);
    await tester.enterText(find.byType(TextField).first, ' Buttered eggs ');
    await _pick(tester, 'Butter', '10');
    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();
    expect((await _entries(tester, db)).single.name, 'Buttered eggs');
    expect(find.text('~72 kcal · ~0 g'), findsWidgets);
  });

  testWidgets('nothing is logged without ingredients', (tester) async {
    final db = await _openBreakfast(tester);
    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();
    expect(find.text('Add at least one ingredient'), findsOneWidget);
    expect(await _entries(tester, db), isEmpty);
  });

  for (final bad in ['', '0', 'four']) {
    testWidgets('an amount of "$bad" is not logged', (tester) async {
      final db = await _openBreakfast(tester);
      await _pick(tester, 'Egg', bad);
      await tester.tap(find.widgetWithText(TextButton, 'Add'));
      await tester.pumpAndSettle();
      expect(find.text('Check the amounts'), findsOneWidget);
      expect(await _entries(tester, db), isEmpty);
    });
  }

  testWidgets('tapping Add twice logs once', (tester) async {
    final db = await _openBreakfast(tester);
    await _pick(tester, 'Egg', '4');
    final add = find.widgetWithText(TextButton, 'Add');
    await tester.tap(add);
    await tester.tap(add, warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(await _entries(tester, db), hasLength(1));
  });

  testWidgets('a removed ingredient is not logged', (tester) async {
    final db = await _openBreakfast(tester);
    await _pick(tester, 'Egg', '4');
    await _pick(tester, 'Toast', '1');
    await tester.tap(find.byTooltip('Remove').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Add'));
    await tester.pumpAndSettle();
    expect((await _entries(tester, db)).single.name, 'Egg');
  });

  testWidgets('leaving with ingredients picked asks before discarding', (
    tester,
  ) async {
    final db = await _openBreakfast(tester);
    await _pick(tester, 'Egg', '4');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(find.text('Egg'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('Add ingredients'), findsOneWidget); // the add sheet
    expect(await _entries(tester, db), isEmpty);
  });

  testWidgets('leaving with nothing picked does not ask', (tester) async {
    await _openBreakfast(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Quick add'), findsOneWidget);
  });

  testWidgets('pickers mark calories as estimates', (tester) async {
    await _openBreakfast(tester);
    await tester.tap(find.text('Add ingredient'));
    await tester.pumpAndSettle();
    expect(find.text('~78 kcal · ~6 g protein per 1 piece'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('~78 kcal'), findsOneWidget);
  });
}
