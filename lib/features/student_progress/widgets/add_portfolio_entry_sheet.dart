import 'package:flutter/material.dart';
import 'package:school_erp_app/core/utils/date_format.dart';
import 'package:school_erp_app/features/student_progress/bloc/portfolio_cubit.dart';
import 'package:school_erp_app/features/student_progress/data/student_progress_models.dart';

/// Opens the Add entry form. Returns true when an entry was saved.
Future<bool> showAddPortfolioEntrySheet(BuildContext context, PortfolioCubit cubit) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _AddEntrySheet(cubit: cubit),
  );
  return saved ?? false;
}

class _AddEntrySheet extends StatefulWidget {
  const _AddEntrySheet({required this.cubit});

  final PortfolioCubit cubit;

  @override
  State<_AddEntrySheet> createState() => _AddEntrySheetState();
}

class _AddEntrySheetState extends State<_AddEntrySheet> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  String _category = 'ACHIEVEMENT';
  DateTime _date = DateTime.now();
  bool _saving = false;
  String _error = '';

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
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

  Future<void> _save() async {
    if (_title.text.trim().isEmpty) {
      setState(() => _error = 'Enter a title.');
      return;
    }
    setState(() {
      _saving = true;
      _error = '';
    });
    final error = await widget.cubit.addEntry(
      category: _category,
      title: _title.text,
      description: _description.text,
      eventDate: _date.toIso8601String().substring(0, 10),
    );
    if (!mounted) return;
    if (error == null) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = error;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      // Lift the form above the keyboard.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Add portfolio entry', style: theme.textTheme.titleMedium),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()),
              items: [
                for (final category in portfolioCategories)
                  DropdownMenuItem(value: category, child: Text(portfolioCategoryLabel(category))),
              ],
              onChanged: _saving ? null : (value) => setState(() => _category = value ?? _category),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              enabled: !_saving,
              maxLength: 180,
              decoration: const InputDecoration(
                labelText: 'Title',
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              enabled: !_saving,
              maxLength: 1000,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _saving ? null : _pickDate,
              icon: const Icon(Icons.event_outlined),
              label: Text('Date: ${formatDisplayDate(_date.toIso8601String())}'),
            ),
            // Shown right above Save, so it is never hidden below the fold.
            if (_error.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(_error, style: TextStyle(color: theme.colorScheme.error)),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }
}
