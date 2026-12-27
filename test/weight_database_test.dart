import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';

void main() {
  test('weights are returned newest first', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await db.addWeight(DateTime(2026, 1, 1), 80);
    await db.addWeight(DateTime(2026, 3, 1), 78);
    await db.addWeight(DateTime(2026, 2, 1), 79);

    final weights = await db.watchWeights().first;
    expect(weights.map((w) => w.kg), [78, 79, 80]);
    expect(weights.first.date, DateTime(2026, 3, 1));
  });

  test('upgrading a v3 database adds the weight table', () async {
    final dir = await Directory.systemTemp.createTemp('food_tracker_test');
    addTearDown(() => dir.delete(recursive: true));
    final file = File('${dir.path}/db.sqlite');

    // Build a v3 database: current schema minus everything added since.
    final old = AppDatabase(NativeDatabase(file));
    await old.saveIngredient(
      IngredientsCompanion.insert(
        name: 'Oats',
        unit: Unit.g,
        refAmount: 100,
        refKcal: 389,
      ),
    );
    await old.customStatement('DROP TABLE weight_entries');
    await old.customStatement('DROP TABLE meal_reminders');
    for (final c in ['manual_kcal', 'manual_protein']) {
      await old.customStatement('ALTER TABLE recipes DROP COLUMN $c');
    }
    await old.customStatement('PRAGMA user_version = 3');
    await old.close();

    final db = AppDatabase(NativeDatabase(file));
    addTearDown(db.close);
    await db.addWeight(DateTime(2026, 12, 1), 75);
    expect((await db.watchWeights().first).single.kg, 75);
    expect((await db.watchIngredients().first).single.name, 'Oats');
  });
}
