import 'package:drift/drift.dart' hide isNull, isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:food_tracker/data/database.dart';

void main() {
  late AppDatabase db;
  late int oats, milk, oatmeal;
  const day = '2026-11-23';

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    oats = await db.saveIngredient(
      IngredientsCompanion.insert(
        name: 'Oats',
        unit: Unit.g,
        refAmount: 100,
        refKcal: 389,
        refProtein: const Value(13),
      ),
    );
    milk = await db.saveIngredient(
      IngredientsCompanion.insert(
        name: 'Milk',
        unit: Unit.ml,
        refAmount: 100,
        refKcal: 50,
        refProtein: const Value(3.6),
      ),
    );
    oatmeal = await db.saveRecipe(
      name: 'Oatmeal',
      lines: [(oats, 30), (milk, 200)],
    );
  });
  tearDown(() => db.close());

  Future<EntryView> only() async => (await db.watchDay(day).first).single;

  test('adding a recipe snapshots its lines', () async {
    await db.addRecipeToDay(oatmeal, day, Slot.breakfast);
    final e = await only();
    expect(e.total.kcal, closeTo(116.7 + 100, 0.01));
    expect(e.total.protein, closeTo(3.9 + 7.2, 0.01));
    expect(e.edited, isFalse);
    expect((await db.getRecipe(oatmeal)).lastUsedAt, isNotNull);
  });

  test(
    'editing the entry leaves the recipe alone and marks it edited',
    () async {
      await db.addRecipeToDay(oatmeal, day, Slot.breakfast);
      final line = (await only()).lines.firstWhere((l) => l.name == 'Oats');
      await db.updateLineAmount(line.id, 45);
      final e = await only();
      expect(e.edited, isTrue);
      expect(e.total.kcal, closeTo(175.05 + 100, 0.01));
      final items = await db.recipeItems(oatmeal);
      expect(items.firstWhere((i) => i.ingredient.id == oats).amount, 30);
    },
  );

  test(
    'editing the recipe or ingredient never changes existing entries',
    () async {
      await db.addRecipeToDay(oatmeal, day, Slot.breakfast);
      final before = (await only()).total.kcal;
      await db.saveRecipe(id: oatmeal, name: 'Oatmeal', lines: [(oats, 80)]);
      await db.saveIngredient(
        IngredientsCompanion(
          id: Value(oats),
          name: const Value('Oats'),
          unit: const Value(Unit.g),
          refAmount: const Value(100),
          refKcal: const Value(999),
          refProtein: const Value(13),
        ),
      );
      expect((await only()).total.kcal, before);
    },
  );

  test('reset re-copies the recipe; scale multiplies every line', () async {
    final id = await db.addRecipeToDay(oatmeal, day, Slot.breakfast);
    await db.scaleEntry(id, 1.5);
    expect((await only()).total.kcal, closeTo(216.7 * 1.5, 0.01));
    await db.resetEntryToRecipe(id);
    expect((await only()).edited, isFalse);
  });

  test('deleting a recipe keeps entries; delete and undo an entry', () async {
    final id = await db.addRecipeToDay(oatmeal, day, Slot.breakfast);
    await db.deleteRecipe(oatmeal);
    var e = await only();
    expect(e.entry.sourceRecipeId, isNull);
    expect(e.lines, hasLength(2));
    final d = await db.deleteEntry(id);
    expect(await db.watchDay(day).first, isEmpty);
    await db.restoreEntry(d);
    e = await only();
    expect(e.lines, hasLength(2));
  });

  test('quick add and save as recipe', () async {
    await db.addQuick(day, Slot.lunch, name: 'Sandwich', kcal: 450);
    expect((await only()).total.kcal, 450);
    final id = await db.addRecipeToDay(oatmeal, day, Slot.dinner);
    await db.scaleEntry(id, 2);
    final rid = await db.saveEntryAsRecipe(id, 'Big oatmeal');
    final view = (await db.watchDay(day).first).firstWhere(
      (e) => e.entry.id == id,
    );
    expect(view.entry.sourceRecipeId, rid);
    expect(view.edited, isFalse);
  });

  test('edited compares against the logged snapshot, not the recipe', () async {
    final id = await db.addRecipeToDay(oatmeal, day, Slot.breakfast);
    await db.saveRecipe(id: oatmeal, name: 'Oatmeal', lines: [(oats, 80)]);
    expect((await only()).edited, isFalse);

    final milkLine = (await only()).lines.firstWhere((l) => l.name == 'Milk');
    await db.deleteLine(milkLine.id);
    expect((await only()).edited, isTrue, reason: 'line removed');

    await db.resetEntryToRecipe(id);
    expect((await only()).edited, isFalse, reason: 'reset is a new snapshot');

    final ing = (await db.watchIngredients().first).first;
    await db.addLine(id, ing, 10);
    expect((await only()).edited, isTrue, reason: 'line added');
  });

  test('piece/cup ingredients can be logged on their own', () async {
    final coffee = await db.saveIngredient(
      IngredientsCompanion.insert(
        name: 'Starbucks latte',
        unit: Unit.piece,
        refAmount: 1,
        refKcal: 190,
        refProtein: const Value(12),
      ),
    );
    await db.addIngredientToDay(coffee, day, Slot.snack);
    var e = await only();
    expect(e.entry.name, 'Starbucks latte');
    expect(e.entry.sourceRecipeId, isNull);
    expect(e.total.kcal, 190);
    expect(e.edited, isFalse);
    expect(
      (await db.watchIngredients().first)
          .firstWhere((i) => i.id == coffee)
          .lastUsedAt,
      isNotNull,
    );

    await db.updateLineAmount(e.lines.single.id, 2);
    e = await only();
    expect(e.total.kcal, 380);
    expect(e.edited, isTrue);

    expect(
      () => db.addIngredientToDay(oats, day, Slot.snack),
      throwsArgumentError,
    );
  });

  test('undo after the meal was deleted restores the entry unlinked', () async {
    final id = await db.addRecipeToDay(oatmeal, day, Slot.breakfast);
    final d = await db.deleteEntry(id);
    await db.deleteRecipe(oatmeal);
    await db.restoreEntry(d);
    final e = await only();
    expect(e.entry.sourceRecipeId, isNull);
    expect(e.lines, hasLength(2));
    expect(e.total.kcal, closeTo(216.7, 0.01));
  });

  test('archived ingredients are hidden but still count in recipes', () async {
    await db.archiveIngredient(milk);
    final names = (await db.watchIngredients().first).map((i) => i.name);
    expect(names, ['Oats']);
    final recipe = (await db.watchRecipes().first).single;
    expect(recipe.total.kcal, closeTo(216.7, 0.01));
    await db.addRecipeToDay(oatmeal, day, Slot.breakfast);
    expect((await only()).lines, hasLength(2));
  });

  test('editing an ingredient keeps when it was last used', () async {
    final latte = await db.saveIngredient(
      IngredientsCompanion.insert(
        name: 'Latte',
        unit: Unit.piece,
        refAmount: 1,
        refKcal: 190,
      ),
    );
    await db.addIngredientToDay(latte, day, Slot.snack);
    await db.saveIngredient(
      IngredientsCompanion(
        id: Value(latte),
        name: const Value('Oat latte'),
        unit: const Value(Unit.piece),
        refAmount: const Value(1),
        refKcal: const Value(150),
        refProtein: const Value(3),
      ),
    );
    final edited = (await db.watchIngredients().first).firstWhere(
      (i) => i.id == latte,
    );
    expect(edited.name, 'Oat latte');
    expect(edited.refKcal, 150);
    expect(edited.lastUsedAt, isNotNull);
  });

  test('duplicating a meal copies its lines under a new name', () async {
    final copy = await db.duplicateRecipe(oatmeal);
    expect((await db.getRecipe(copy)).name, 'Oatmeal (copy)');
    final items = await db.recipeItems(copy);
    expect(
      [for (final i in items) (i.ingredient.id, i.amount)],
      [(oats, 30.0), (milk, 200.0)],
    );
  });

  test('a quick add can be edited, and its protein is optional', () async {
    final id = await db.addQuick(day, Slot.lunch, name: 'Soup', kcal: 300);
    expect((await only()).total.protein, 0);
    await db.updateQuick(id, name: 'Lentil soup', kcal: 320, protein: 18);
    final e = await only();
    expect(e.entry.name, 'Lentil soup');
    expect(e.total.kcal, 320);
    expect(e.total.protein, 18);
    expect(e.isQuick, isTrue);
  });
}
