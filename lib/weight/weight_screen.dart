import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import 'reminder_schedule.dart';

/// Screen for logging and reviewing weight measurements.
class WeightScreen extends ConsumerWidget {
  const WeightScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.read(databaseProvider);
    final entries = ref.watch(weightsProvider).value;
    final loc = MaterialLocalizations.of(context);
    final theme = Theme.of(context);

    Future<void> add() async {
      final result = await showDialog<(double, DateTime)>(
        context: context,
        builder: (_) => const _AddWeightDialog(),
      );
      if (result == null) return;
      final (kg, date) = result;
      await db.addWeight(date, kg);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Weight')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: add,
        icon: const Icon(Icons.add),
        label: const Text('Log weight'),
      ),
      body: entries == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.only(bottom: 96),
              children: [
                if (!hasMeasurementForMonth(
                  entries.map((e) => e.date),
                  DateTime.now(),
                ))
                  Card(
                    margin: const EdgeInsets.all(16),
                    color: theme.colorScheme.secondaryContainer,
                    child: ListTile(
                      leading: const Icon(Icons.notifications_active),
                      title: Text(
                        'No weigh-in yet for '
                        '${loc.formatMonthYear(DateTime.now())}',
                      ),
                      subtitle: const Text(
                        "You'll get a daily reminder until you log one.",
                      ),
                    ),
                  ),
                if (entries.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(32),
                    child: Center(child: Text('No measurements yet.')),
                  ),
                for (final (i, e) in entries.indexed)
                  Dismissible(
                    key: ValueKey(e.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      color: theme.colorScheme.errorContainer,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 24),
                      child: const Icon(Icons.delete_outline),
                    ),
                    onDismissed: (_) async {
                      final messenger = ScaffoldMessenger.of(context);
                      final deleted = await db.deleteWeight(e.id);
                      messenger
                        ..clearSnackBars()
                        ..showSnackBar(
                          SnackBar(
                            content: Text('Deleted ${_fmt(e.kg)} kg'),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: () => db.restoreWeight(deleted),
                            ),
                          ),
                        );
                    },
                    child: ListTile(
                      title: Text('${_fmt(e.kg)} kg'),
                      subtitle: Text(loc.formatMediumDate(e.date)),
                      trailing: i + 1 < entries.length
                          ? _Delta(e.kg - entries[i + 1].kg)
                          : null,
                    ),
                  ),
              ],
            ),
    );
  }
}

String _fmt(double v) => v.toStringAsFixed(1);

class _Delta extends StatelessWidget {
  const _Delta(this.diff);
  final double diff;

  @override
  Widget build(BuildContext context) {
    final rounded = double.parse(diff.toStringAsFixed(1));
    final sign = rounded > 0 ? '+' : '';
    return Text(
      '$sign${_fmt(rounded)} kg',
      style: Theme.of(context).textTheme.bodyMedium,
    );
  }
}

class _AddWeightDialog extends StatefulWidget {
  const _AddWeightDialog();

  @override
  State<_AddWeightDialog> createState() => _AddWeightDialogState();
}

class _AddWeightDialogState extends State<_AddWeightDialog> {
  final _controller = TextEditingController();
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now(),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    final value = double.tryParse(_controller.text.trim().replaceAll(',', '.'));
    if (value == null || !value.isFinite || value <= 0) {
      setState(() => _error = 'Enter a valid weight');
      return;
    }
    Navigator.of(context).pop((value, _date));
  }

  @override
  Widget build(BuildContext context) {
    final loc = MaterialLocalizations.of(context);
    return AlertDialog(
      title: const Text('Log weight'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Weight',
              suffixText: 'kg',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: 8),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.calendar_today),
            title: Text(loc.formatMediumDate(_date)),
            onTap: _pickDate,
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Save')),
      ],
    );
  }
}
