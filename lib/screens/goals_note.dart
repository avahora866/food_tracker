import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/database.dart';
import '../providers.dart';
import 'common.dart';

/// Top of a day: what was eaten, against the daily goals if there are any.
class GoalsNote extends ConsumerWidget {
  const GoalsNote({super.key, required this.total});

  final Nutr total;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final loaded = ref.watch(goalsProvider);
    // The plain totals would flash up before the goals on every start.
    if (loaded.isLoading && !loaded.hasValue) return const SizedBox.shrink();
    final goals = loaded.value;

    Future<void> edit() async {
      final v = await showGoalsDialog(context, initial: goals);
      if (v == null) return;
      await ref
          .read(databaseProvider)
          .saveGoals(kcal: v.kcal, protein: v.protein);
    }

    if (goals?.kcal == null && goals?.protein == null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${total.kcal.round()}',
                  style: Theme.of(context).textTheme.displaySmall,
                ),
                const Text(' kcal'),
                const Spacer(),
                Text('${total.protein.round()} g protein'),
              ],
            ),
            TextButton(
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              onPressed: edit,
              child: const Text('Set goals'),
            ),
          ],
        ),
      );
    }

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: edit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              _GoalRow(
                label: 'Calories',
                unit: 'kcal',
                eaten: total.kcal.round(),
                goal: goals?.kcal?.round(),
                status: (left) => left < 0 ? '${-left} over' : '$left left',
              ),
              const SizedBox(height: 16),
              _GoalRow(
                label: 'Protein',
                unit: 'g',
                eaten: total.protein.round(),
                goal: goals?.protein?.round(),
                status: (left) => left <= 0 ? 'Goal reached' : '$left g left',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GoalRow extends StatelessWidget {
  const _GoalRow({
    required this.label,
    required this.unit,
    required this.eaten,
    required this.goal,
    required this.status,
  });

  final String label;
  final String unit;

  /// Whole numbers, so that eaten and left add up to the goal on screen.
  final int eaten;
  final int? goal;

  /// Describes what's left; negative when over.
  final String Function(int left) status;

  @override
  Widget build(BuildContext context) {
    final goal = this.goal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Wraps when large text doesn't fit on one line.
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(label, style: Theme.of(context).textTheme.titleSmall),
            Text(goal == null ? '$eaten $unit' : '$eaten / $goal $unit'),
          ],
        ),
        if (goal != null) ...[
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: (eaten / goal).clamp(0.0, 1.0),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            semanticsLabel: label,
          ),
          const SizedBox(height: 4),
          Text(
            status(goal - eaten),
            textAlign: TextAlign.end,
            style: mutedStyle(context),
          ),
        ],
      ],
    );
  }
}

typedef GoalValues = ({double? kcal, double? protein});

/// Asks for both goals; an empty field clears that goal. Null if cancelled.
Future<GoalValues?> showGoalsDialog(BuildContext context, {Goals? initial}) {
  String text(double? v) => v == null ? '' : formatAmount(v);
  final kcal = TextEditingController(text: text(initial?.kcal));
  final protein = TextEditingController(text: text(initial?.protein));
  const numeric = TextInputType.numberWithOptions(decimal: true);
  String? kcalError, proteinError;

  /// Goals are shown as whole numbers, so anything below 1 makes no sense.
  String? check(String s) => s.trim().isEmpty || (parseAmount(s) ?? 0) >= 1
      ? null
      : 'Enter a number of 1 or more, or leave empty';

  return showDialog<GoalValues>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        void submit() {
          setState(() {
            kcalError = check(kcal.text);
            proteinError = check(protein.text);
          });
          if (kcalError != null || proteinError != null) return;
          Navigator.pop(ctx, (
            kcal: parseAmount(kcal.text),
            protein: parseAmount(protein.text),
          ));
        }

        return AlertDialog(
          title: const Text('Daily goals'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: kcal,
                  autofocus: true,
                  keyboardType: numeric,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: 'Calories, kcal',
                    errorText: kcalError,
                    errorMaxLines: 2,
                  ),
                ),
                TextField(
                  controller: protein,
                  keyboardType: numeric,
                  decoration: InputDecoration(
                    labelText: 'Protein, g',
                    helperText: 'Leave empty for no goal',
                    errorText: proteinError,
                    errorMaxLines: 2,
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
