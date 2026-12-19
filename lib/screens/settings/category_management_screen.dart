import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../providers/category_provider.dart';

class CategoryManagementScreen extends StatelessWidget {
  const CategoryManagementScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CategoryProvider>();
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton.extended(onPressed: () => _add(context), icon: const Icon(Icons.add), label: const Text('Add category')),
      body: ListView(
        children: [for (final category in provider.categories) ListTile(
          leading: CircleAvatar(backgroundColor: category.color.withValues(alpha: .16), child: Icon(category.icon, color: category.color)),
          title: Text(category.name),
          subtitle: Text(category.isCustom ? 'Custom category' : 'Built-in category'),
          trailing: category.isCustom ? IconButton(icon: const Icon(Icons.delete_outline), onPressed: () => provider.remove(category.id)) : null,
        )],
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final controller = TextEditingController();
    final name = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: const Text('New category'), content: TextField(controller: controller, autofocus: true, maxLength: 24, decoration: const InputDecoration(labelText: 'Category name')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Add'))]));
    if (name != null && name.isNotEmpty && context.mounted) await context.read<CategoryProvider>().add(name, AppColors.catOthers);
    controller.dispose();
  }
}
