import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../providers.dart';
import 'common.dart';
import 'ingredients_screen.dart';

class _Line {
  _Line(this.ingredient, double amount)
    : amount = amount,
      controller = TextEditingController(text: formatAmount(amount));

  final Ingredient ingredient;
  double amount;
  final TextEditingController controller;
}

/// Create or edit a saved meal. Saving never changes existing log entries.
/// Pops with the saved recipe's id, or null if nothing was saved.
class RecipeEditorScreen extends ConsumerStatefulWidget {
  const RecipeEditorScreen({super.key, this.recipeId, this.defaultSlot});

  final int? recipeId;
  final Slot? defaultSlot;

  @override
  ConsumerState<RecipeEditorScreen> createState() => _RecipeEditorState();
}

class _RecipeEditorState extends ConsumerState<RecipeEditorScreen> {
  final _name = TextEditingController();

  /// Only used, and only shown, while there are no ingredients.
  final _kcal = TextEditingController();
  final _protein = TextEditingController();
  Slot? _slot;
  final List<_Line> _lines = [];
  bool _loaded = false;
  bool _saving = false;

  /// Set once the user changes anything, so leaving can ask first.
  bool _dirty = false;

  AppDatabase get _db => ref.read(databaseProvider);

  @override
  void initState() {
    super.initState();
    _slot = widget.defaultSlot;
    _load();
  }

  Future<void> _load() async {
    final id = widget.recipeId;
    if (id != null) {
      final r = await _db.getRecipe(id);
      final items = await _db.recipeItems(id);
      _name.text = r.name;
      _slot = r.defaultSlot;
      if (r.manualKcal != null) _kcal.text = formatAmount(r.manualKcal!);
      if (r.manualProtein != null) {
        _protein.text = formatAmount(r.manualProtein!);
      }
      _lines.addAll([for (final i in items) _Line(i.ingredient, i.amount)]);
    }
    if (mounted) setState(() => _loaded = true);
  }

  @override
  void dispose() {
    _name.dispose();
    _kcal.dispose();
    _protein.dispose();
    for (final l in _lines) {
      l.controller.dispose();
    }
    super.dispose();
  }

  Future<void> _addIngredient() async {
    final ing = await Navigator.push<Ingredient>(
      context,
      MaterialPageRoute(builder: (_) => const IngredientsScreen(pick: true)),
    );
    if (ing != null) {
      setState(() {
        _lines.add(_Line(ing, ing.refAmount));
        _dirty = true;
      });
    }
  }

  /// Returns false, after saying why, if the meal can't be saved yet.
  Future<bool> _save() async {
    if (_saving) return false;
    final name = _name.text.trim();
    if (name.isEmpty) {
      showMessage(context, 'Give the meal a name');
      return false;
    }
    final kcal = parseAmount(_kcal.text);
    final protein = parseAmount(_protein.text);
    if (_lines.isEmpty) {
      if (_kcal.text.trim().isEmpty) {
        showMessage(context, 'Enter the calories or add an ingredient');
        return false;
      }
      if (kcal == null ||
          (protein == null && _protein.text.trim().isNotEmpty)) {
        showMessage(context, 'Check the calories and protein');
        return false;
      }
    }
    final amounts = [for (final l in _lines) parseAmount(l.controller.text)];
    if (amounts.any((a) => a == null || a <= 0)) {
      showMessage(context, 'Check the amounts');
      return false;
    }
    _saving = true;
    final nav = Navigator.of(context);
    try {
      final id = await _db.saveRecipe(
        id: widget.recipeId,
        name: name,
        defaultSlot: _slot,
        lines: [
          for (var i = 0; i < _lines.length; i++)
            (_lines[i].ingredient.id, amounts[i]!),
        ],
        kcal: kcal,
        protein: protein,
      );
      _dirty = false;
      nav.pop(id);
      return true;
    } finally {
      _saving = false;
    }
  }

  /// Back with unsaved changes: save, discard or keep editing.
  Future<void> _confirmLeave() async {
    final choice = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save changes?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Discard'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (!mounted || choice == null) return;
    if (choice) {
      await _save();
    } else {
      setState(() => _dirty = false);
      Navigator.of(context).pop();
    }
  }

  Widget _manualField(TextEditingController controller, String label) =>
      TextField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() => _dirty = true),
      );

  @override
  Widget build(BuildContext context) {
    if (!_loaded) return const Scaffold();
    final total = _lines.map((l) => l.ingredient.nutrFor(l.amount)).sum;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.recipeId == null ? 'New meal' : 'Edit meal'),
          actions: [TextButton(onPressed: _save, child: const Text('Save'))],
        ),
        body: ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _name,
                autofocus: widget.recipeId == null,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Name'),
                // setState so the back button's PopScope sees the change.
                onChanged: (_) {
                  if (!_dirty) setState(() => _dirty = true);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final s in Slot.values)
                    ChoiceChip(
                      label: Text(s.label),
                      selected: _slot == s,
                      onSelected: (on) => setState(() {
                        _slot = on ? s : null;
                        _dirty = true;
                      }),
                    ),
                ],
              ),
            ),
            if (_lines.isEmpty)
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Expanded(child: _manualField(_kcal, 'kcal')),
                    const SizedBox(width: 16),
                    Expanded(
                      child: _manualField(_protein, 'Protein, g (optional)'),
                    ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  total.label,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
            for (final l in _lines)
              ListTile(
                title: Text(l.ingredient.name),
                subtitle: Text(
                  l.ingredient.nutrFor(l.amount).label,
                  style: mutedStyle(context),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AmountField(
                      controller: l.controller,
                      unit: l.ingredient.unit,
                      onChanged: (v) => setState(() {
                        l.amount = v;
                        _dirty = true;
                      }),
                    ),
                    IconButton(
                      tooltip: 'Remove',
                      icon: const Icon(Icons.close),
                      onPressed: () => setState(() {
                        _lines.remove(l);
                        _dirty = true;
                      }),
                    ),
                  ],
                ),
              ),
            ListTile(
              leading: const Icon(Icons.add),
              title: const Text('Add ingredient'),
              onTap: _addIngredient,
            ),
          ],
        ),
      ),
    );
  }
}
