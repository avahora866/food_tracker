import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../providers.dart';
import 'common.dart';
import 'ingredients_screen.dart';

/// Puts ingredients together and logs them as one entry, without saving a
/// meal. Pops with true once logged.
class LogIngredientsScreen extends ConsumerStatefulWidget {
  const LogIngredientsScreen({
    super.key,
    required this.day,
    required this.slot,
  });

  final String day;
  final Slot slot;

  @override
  ConsumerState<LogIngredientsScreen> createState() =>
      _LogIngredientsScreenState();
}

class _LogIngredientsScreenState extends ConsumerState<LogIngredientsScreen> {
  final _name = TextEditingController();
  final List<IngredientLine> _lines = [];

  /// Set once Add goes through, so a double tap logs once.
  bool _saving = false;

  @override
  void dispose() {
    _name.dispose();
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
    if (ing == null || !mounted) return;
    setState(() => _lines.add(IngredientLine(ing, ing.refAmount)));
  }

  Future<void> _log() async {
    if (_saving) return;
    if (_lines.isEmpty) {
      showMessage(context, 'Add at least one ingredient');
      return;
    }
    final amounts = [for (final l in _lines) l.validAmount];
    if (amounts.contains(null)) {
      showMessage(context, 'Check the amounts');
      return;
    }
    _saving = true;
    final nav = Navigator.of(context);
    final name = _name.text.trim();
    try {
      await ref
          .read(databaseProvider)
          .addIngredientsToDay(
            [
              for (var i = 0; i < _lines.length; i++)
                (_lines[i].ingredient.id, amounts[i]!),
            ],
            widget.day,
            widget.slot,
            name: name.isEmpty ? null : name,
          );
      nav.pop(true);
    } finally {
      _saving = false;
    }
  }

  Future<void> _confirmLeave() async {
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard these ingredients?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Keep editing'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    if (discard == true && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _lines.isEmpty,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _confirmLeave();
    },
    child: Scaffold(
      appBar: AppBar(
        title: Text(widget.slot.label),
        actions: [TextButton(onPressed: _log, child: const Text('Add'))],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Name (optional)'),
            ),
          ),
          if (_lines.isNotEmpty)
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                _lines.map((l) => l.nutr).sum.label,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
          for (final l in _lines)
            IngredientLineTile(
              key: ObjectKey(l),
              line: l,
              onAmount: (v) => setState(() => l.amount = v),
              onRemove: () => setState(() => _lines.remove(l)),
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
