import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../providers.dart';
import 'common.dart';
import 'log_ingredients_screen.dart';
import 'recipe_editor_screen.dart';

Future<void> showAddMealSheet(
  BuildContext context, {
  required String day,
  required Slot slot,
}) => showModalBottomSheet(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => FractionallySizedBox(
    heightFactor: 0.85,
    child: _AddMealSheet(day: day, slot: slot),
  ),
);

class _AddMealSheet extends ConsumerStatefulWidget {
  const _AddMealSheet({required this.day, required this.slot});

  final String day;
  final Slot slot;

  @override
  ConsumerState<_AddMealSheet> createState() => _AddMealSheetState();
}

class _AddMealSheetState extends ConsumerState<_AddMealSheet> {
  String _query = '';

  /// Set while an add is running, so a double tap logs once.
  bool _busy = false;

  /// Runs [add] once, then closes the sheet if it logged something.
  Future<void> _addAndClose(Future<bool> Function() add) async {
    if (_busy) return;
    _busy = true;
    final nav = Navigator.of(context);
    try {
      if (await add() && mounted) nav.pop();
    } finally {
      _busy = false;
    }
  }

  /// This slot's meals first, then most recently used, then by name.
  List<_Pickable> _sorted(List<_Pickable> all) {
    final q = _query.toLowerCase();
    return all.where((p) => p.name.toLowerCase().contains(q)).toList()
      ..sort((a, b) {
        final bySlot = a.slotRank.compareTo(b.slotRank);
        if (bySlot != 0) return bySlot;
        final ta = a.lastUsedAt, tb = b.lastUsedAt;
        if (ta != tb) {
          if (ta == null) return 1;
          if (tb == null) return -1;
          return tb.compareTo(ta);
        }
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
  }

  @override
  Widget build(BuildContext context) {
    final db = ref.read(databaseProvider);
    final items = _sorted([
      for (final r in ref.watch(recipesProvider).value ?? <RecipeSummary>[])
        _Pickable(
          name: r.recipe.name,
          kcal: r.total.kcal,
          lastUsedAt: r.recipe.lastUsedAt,
          slotRank: r.recipe.defaultSlot == widget.slot ? 0 : 1,
          add: () => db.addRecipeToDay(r.recipe.id, widget.day, widget.slot),
        ),
      for (final i in ref.watch(ingredientsProvider).value ?? <Ingredient>[])
        if (i.loggableAlone)
          _Pickable(
            name: i.name,
            unit: i.unit,
            kcal: i.nutrFor(1).kcal,
            lastUsedAt: i.lastUsedAt,
            slotRank: 1,
            add: () => db.addIngredientToDay(i.id, widget.day, widget.slot),
          ),
    ]);

    return Padding(
      // Keep the list above the keyboard while searching.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Add to ${widget.slot.label}',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
              ),
              onChanged: (s) => setState(() => _query = s),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.bolt_outlined),
            title: const Text('Quick add'),
            onTap: () => _addAndClose(() async {
              final v = await showQuickAddDialog(context);
              if (v == null) return false;
              await db.addQuick(
                widget.day,
                widget.slot,
                name: v.name,
                kcal: v.kcal,
                protein: v.protein,
              );
              return true;
            }),
          ),
          ListTile(
            leading: const Icon(Icons.egg_outlined),
            title: const Text('Add ingredients'),
            subtitle: Text(
              'Logged as one meal, not saved to My meals',
              style: mutedStyle(context),
            ),
            onTap: () => _addAndClose(
              () async =>
                  await Navigator.push<bool>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => LogIngredientsScreen(
                        day: widget.day,
                        slot: widget.slot,
                      ),
                    ),
                  ) ??
                  false,
            ),
          ),
          ListTile(
            leading: const Icon(Icons.add),
            title: const Text('New meal'),
            subtitle: Text(
              'Saved to My meals and added to ${widget.slot.label}',
              style: mutedStyle(context),
            ),
            // A meal made from here is logged straight away.
            onTap: () => _addAndClose(() async {
              final id = await Navigator.push<int>(
                context,
                MaterialPageRoute(
                  builder: (_) => RecipeEditorScreen(defaultSlot: widget.slot),
                ),
              );
              if (id == null) return false;
              await db.addRecipeToDay(id, widget.day, widget.slot);
              return true;
            }),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              children: [
                for (final p in items)
                  ListTile(
                    title: Text(p.name),
                    subtitle: p.unit == null
                        ? null
                        : Text('1 ${p.unit!.name}', style: mutedStyle(context)),
                    trailing: Text(
                      '${estimate(p.kcal)} kcal',
                      style: mutedStyle(context),
                    ),
                    onTap: () => _addAndClose(() async {
                      await p.add();
                      return true;
                    }),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A row in the picker: a saved meal, or a piece/cup ingredient logged alone.
class _Pickable {
  _Pickable({
    required this.name,
    required this.kcal,
    required this.lastUsedAt,
    required this.slotRank,
    required this.add,
    this.unit,
  });

  final String name;
  final double kcal;
  final DateTime? lastUsedAt;
  final int slotRank;
  final Future<void> Function() add;

  /// Set for ingredients only.
  final Unit? unit;
}
