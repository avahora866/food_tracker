import 'package:flutter/material.dart';

import '../data/database.dart';

TextStyle? mutedStyle(BuildContext context) => Theme.of(context)
    .textTheme
    .bodySmall
    ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);

void showMessage(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

/// Amount field that accepts fractions ("1/3") as well as decimals.
class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.unit,
    this.onChanged,
  });

  final TextEditingController controller;
  final Unit unit;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 96,
    child: TextField(
      controller: controller,
      textAlign: TextAlign.end,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(isDense: true, suffixText: unit.name),
      onChanged: (s) {
        final v = parseAmount(s);
        if (v != null) onChanged?.call(v);
      },
    ),
  );
}

/// An ingredient and its amount while a meal is being put together.
class IngredientLine {
  IngredientLine(this.ingredient, this.amount)
    : controller = TextEditingController(text: formatAmount(amount));

  final Ingredient ingredient;

  /// Last valid amount typed, for the running total.
  double amount;
  final TextEditingController controller;

  Nutr get nutr => ingredient.nutrFor(amount);

  /// The amount as typed, or null if it can't be saved.
  double? get validAmount {
    final v = parseAmount(controller.text);
    return v == null || v <= 0 ? null : v;
  }
}

class IngredientLineTile extends StatelessWidget {
  const IngredientLineTile({
    super.key,
    required this.line,
    required this.onAmount,
    required this.onRemove,
  });

  final IngredientLine line;
  final ValueChanged<double> onAmount;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => ListTile(
    title: Text(line.ingredient.name),
    subtitle: Text(line.nutr.label, style: mutedStyle(context)),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AmountField(
          controller: line.controller,
          unit: line.ingredient.unit,
          onChanged: onAmount,
        ),
        IconButton(
          tooltip: 'Remove',
          icon: const Icon(Icons.close),
          onPressed: onRemove,
        ),
      ],
    ),
  );
}

/// Asks for a single line of text. Returns null if cancelled or empty.
Future<String?> promptText(
  BuildContext context, {
  required String title,
  String initial = '',
  String action = 'Save',
}) {
  final c = TextEditingController(text: initial);
  return showDialog<String>(
    context: context,
    builder: (ctx) {
      void submit() {
        final v = c.text.trim();
        if (v.isNotEmpty) Navigator.pop(ctx, v);
      }

      return AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          onSubmitted: (_) => submit(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: submit, child: Text(action)),
        ],
      );
    },
  );
}

typedef QuickValues = ({String name, double kcal, double? protein});

/// Name, kcal and optional protein for a one-off entry.
Future<QuickValues?> showQuickAddDialog(
  BuildContext context, {
  LogEntry? initial,
}) {
  final name = TextEditingController(text: initial?.name ?? '');
  final kcal = TextEditingController(
    text: initial?.quickKcal == null ? '' : formatAmount(initial!.quickKcal!),
  );
  final protein = TextEditingController(
    text: initial?.quickProtein == null
        ? ''
        : formatAmount(initial!.quickProtein!),
  );
  const numeric = TextInputType.numberWithOptions(decimal: true);

  String? kcalError, proteinError, nameError;

  return showDialog<QuickValues>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          final n = name.text.trim();
          final k = parseAmount(kcal.text);
          final p = protein.text.trim().isEmpty
              ? null
              : parseAmount(protein.text);
          final badProtein = protein.text.trim().isNotEmpty && p == null;
          setState(() {
            nameError = n.isEmpty ? 'Enter a name' : null;
            kcalError = k == null ? 'Enter a number' : null;
            proteinError = badProtein ? 'Enter a number or leave empty' : null;
          });
          if (n.isEmpty || k == null || badProtein) return;
          Navigator.pop(ctx, (name: n, kcal: k, protein: p));
        }

        return AlertDialog(
          title: Text(switch (initial) {
            null => 'Quick add',
            LogEntry(sourceRecipeId: null) => 'Edit quick add',
            _ => 'Edit logged meal',
          }),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  autofocus: initial == null,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: 'Name',
                    errorText: nameError,
                  ),
                ),
                TextField(
                  controller: kcal,
                  keyboardType: numeric,
                  decoration: InputDecoration(
                    labelText: 'kcal',
                    errorText: kcalError,
                  ),
                ),
                TextField(
                  controller: protein,
                  keyboardType: numeric,
                  decoration: InputDecoration(
                    labelText: 'Protein, g (optional)',
                    errorText: proteinError,
                  ),
                  onSubmitted: (_) => submit(),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(onPressed: submit, child: const Text('Save')),
          ],
        );
      },
    ),
  );
}
