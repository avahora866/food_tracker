import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/main.dart';
import 'package:food_tracker/providers.dart';
import 'package:food_tracker/reminders/reminder_navigation.dart';

final _now = DateTime(2026, 12, 27, 13, 5);

Future<AppDatabase> _boot(WidgetTester tester) async {
  tester.view.physicalSize = const Size(360, 740);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  addTearDown(db.close);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const FoodTrackerApp(),
    ),
  );
  await tester.pumpAndSettle();
  return db;
}

void main() {
  /// Calls made to MainActivity.
  final calls = <String>[];
  int dismissed = 0;

  setUp(() {
    calls.clear();
    dismissed = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(const MethodChannel('food_tracker/screen'), (
          c,
        ) async {
          calls.add(c.method);
          return true;
        });
  });

  void open(String day, {required bool openedByItself}) => openMealReminder(
    day,
    Slot.lunch,
    openedByItself: openedByItself,
    onDismiss: () async => dismissed++,
    now: _now,
  );

  testWidgets("tapping today's reminder opens the add sheet", (tester) async {
    await _boot(tester);
    open('2026-12-27', openedByItself: false);
    await tester.pumpAndSettle();
    expect(find.text('Add to Lunch'), findsOneWidget);
  });

  testWidgets('after unlocking, Dismiss clears it and leaves the app', (
    tester,
  ) async {
    await _boot(tester);
    open('2026-12-27', openedByItself: true);
    await tester.pumpAndSettle();
    expect(find.text('Log your lunch'), findsOneWidget);
    expect(find.textContaining('For '), findsNothing);
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Log your lunch'), findsNothing);
    expect(dismissed, 1);
    expect(calls, ['moveToBack']);
  });

  testWidgets("an older reminder shows its date and logs to that day", (
    tester,
  ) async {
    final db = await _boot(tester);
    open('2026-12-26', openedByItself: false);
    await tester.pumpAndSettle();
    expect(find.text('For Saturday 26 December'), findsOneWidget);
    await tester.tap(find.text('Add meal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quick add'));
    await tester.pumpAndSettle();
    final fields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(fields.at(0), 'Soup');
    await tester.enterText(fields.at(1), '300');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    final e = await tester.runAsync(() => db.select(db.logEntries).get());
    expect((e!.single.date, e.single.slot), ('2026-12-26', Slot.lunch));
  });

  testWidgets('a reminder keeps an unsaved meal, and only the newest shows', (
    tester,
  ) async {
    await _boot(tester);
    await tester.tap(find.byTooltip('My meals'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('New meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Half typed');
    await tester.pumpAndSettle();
    open('2026-12-26', openedByItself: true);
    await tester.pumpAndSettle();
    open('2026-12-27', openedByItself: true);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dismiss'));
    await tester.pumpAndSettle();
    expect(find.text('Log your lunch'), findsNothing);
    expect(find.text('Half typed'), findsOneWidget);
  });

  testWidgets('settings show the defaults and save a change', (tester) async {
    final db = await _boot(tester);
    await tester.tap(find.byTooltip('Meal reminders'));
    await tester.pumpAndSettle();
    for (final t in ['9:00 AM', '1:00 PM', '9:00 PM']) {
      expect(find.text(t), findsOneWidget);
    }
    expect(find.text('Snack'), findsNothing);
    await tester.tap(find.byType(Switch).at(1));
    await tester.pumpAndSettle();
    final saved = await tester.runAsync(() => db.watchMealReminders().first);
    expect(saved, [
      const MealReminder(slot: Slot.lunch, minutes: 780, enabled: false),
    ]);
  });
}
