import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';
import 'package:food_tracker/providers.dart';
import 'package:food_tracker/weight/weight_screen.dart';

void main() {
  late AppDatabase db;

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
  });
  tearDown(() => db.close());

  Widget app() => ProviderScope(
    overrides: [databaseProvider.overrideWithValue(db)],
    child: const MaterialApp(home: WeightScreen()),
  );

  testWidgets('logging a weight saves it and hides the banner', (tester) async {
    await tester.pumpWidget(app());
    await tester.pumpAndSettle();

    expect(find.textContaining('No weigh-in yet'), findsOneWidget);
    expect(find.text('No measurements yet.'), findsOneWidget);

    await tester.tap(find.text('Log weight'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '72,4');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('72.4 kg'), findsOneWidget);
    expect(find.textContaining('No weigh-in yet'), findsNothing);
    final saved = await tester.runAsync(() => db.watchWeights().first);
    expect(saved!.single.kg, 72.4);
  });

  testWidgets('shows change from the previous entry; delete and undo', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await db.addWeight(DateTime(2026, 1, 1), 80);
      await db.addWeight(DateTime(2026, 2, 1), 78.5);
    });

    await tester.pumpWidget(app());
    await tester.pumpAndSettle();
    expect(find.text('-1.5 kg'), findsOneWidget);

    await tester.drag(find.text('78.5 kg'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(find.text('78.5 kg'), findsNothing);
    expect(find.text('Deleted 78.5 kg'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('78.5 kg'), findsOneWidget);
    expect(find.text('-1.5 kg'), findsOneWidget);
  });
}
