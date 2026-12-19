import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../data/sample_data.dart';
import '../../models/expense.dart';
import '../../models/recurring_expense.dart';
import '../../providers/category_provider.dart';
import '../../providers/expense_provider.dart';
import '../../providers/recurring_expense_provider.dart';

class RecurringExpensesScreen extends StatelessWidget {
  const RecurringExpensesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final recurring = context.watch<RecurringExpenseProvider>();
    final items = recurring.items;
    return Scaffold(
      appBar: AppBar(title: const Text('Recurring expenses')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add bill'),
      ),
      body: items.isEmpty
          ? const Center(child: Text('Add rent, subscriptions, or regular bills to track upcoming payments.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final category = SampleData.categoryById(item.categoryId);
                final overdue = item.nextDue.isBefore(DateTime.now());
                return Card(
                  child: ListTile(
                    leading: CircleAvatar(backgroundColor: category.color.withValues(alpha: .16), child: Icon(category.icon, color: category.color)),
                    title: Text(item.title),
                    subtitle: Text('${category.name} · ${overdue ? 'Due now' : 'Due ${Formatters.dateShort(item.nextDue)}'}'),
                    trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(Formatters.money(item.amount), style: const TextStyle(fontWeight: FontWeight.w700)),
                      PopupMenuButton<String>(
                      tooltip: 'Bill actions',
                      onSelected: (value) async {
                        if (value == 'paid') {
                          context.read<ExpenseProvider>().addExpense(Expense(id: 'e${DateTime.now().microsecondsSinceEpoch}', title: item.title, amount: item.amount, categoryId: item.categoryId, date: DateTime.now(), note: item.note));
                          await recurring.markPaid(item);
                        } else {
                          await recurring.remove(item.id);
                        }
                      },
                      itemBuilder: (_) => const [PopupMenuItem(value: 'paid', child: Text('Mark paid and add expense')), PopupMenuItem(value: 'delete', child: Text('Remove'))],
                    )]),
                    subtitleTextStyle: TextStyle(color: overdue ? AppColors.danger : null),
                    isThreeLine: false,
                    titleAlignment: ListTileTitleAlignment.center,
                    dense: false,
                    // amount shown as a compact trailing label before the menu
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                );
              },
            ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final title = TextEditingController();
    final amount = TextEditingController();
    final categories = context.read<CategoryProvider>().categories.where((c) => c.id != 'savings').toList();
    var categoryId = categories.isEmpty ? 'others' : categories.first.id;
    var due = DateTime.now().add(const Duration(days: 1));
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setState) => AlertDialog(
        title: const Text('Add recurring bill'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: const InputDecoration(labelText: 'Bill name')),
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(initialValue: categoryId, items: [for (final c in categories) DropdownMenuItem(value: c.id, child: Text(c.name))], onChanged: (v) { if (v != null) setState(() => categoryId = v); }),
          TextButton.icon(onPressed: () async { final picked = await showDatePicker(context: ctx, initialDate: due, firstDate: DateTime.now().subtract(const Duration(days: 365)), lastDate: DateTime.now().add(const Duration(days: 365))); if (picked != null) setState(() => due = picked); }, icon: const Icon(Icons.calendar_month), label: Text('Next due: ${Formatters.dateShort(due)}')),
        ]),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Save'))],
      )),
    );
    if (result == true) {
      final parsed = double.tryParse(amount.text.trim());
      if (title.text.trim().isNotEmpty && parsed != null && parsed > 0 && context.mounted) {
        await context.read<RecurringExpenseProvider>().add(RecurringExpense(id: 'r${DateTime.now().microsecondsSinceEpoch}', title: title.text.trim(), amount: parsed, categoryId: categoryId, nextDue: due));
      }
    }
    title.dispose();
    amount.dispose();
  }
}
