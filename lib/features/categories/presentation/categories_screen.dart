import 'package:drift/drift.dart' show Value;
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/categories/presentation/providers/category_providers.dart';
import 'package:money_matters/shared/providers/database_provider.dart';
import 'package:uuid/uuid.dart';

class CategoriesScreen extends ConsumerWidget {
  const CategoriesScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    final form = GlobalKey<FormState>();
    var name = '';
    var kind = 'expense';
    final save = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('New category'),
        scrollable: true,
        content: Form(
          key: form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                decoration: const InputDecoration(labelText: 'Category name'),
                textCapitalization: TextCapitalization.words,
                maxLength: 60,
                onChanged: (value) => name = value.trim(),
                validator: (_) =>
                    name.isEmpty ? 'Enter a category name.' : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                decoration: const InputDecoration(labelText: 'Type'),
                initialValue: kind,
                items: const [
                  DropdownMenuItem(value: 'expense', child: Text('Expense')),
                  DropdownMenuItem(value: 'income', child: Text('Income')),
                ],
                onChanged: (value) => kind = value ?? 'expense',
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (form.currentState!.validate()) Navigator.pop(context, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (save != true || !context.mounted) return;
    try {
      await db.transaction(() async {
        final rows = await db.select(db.categories).get();
        if (rows.any(
          (row) =>
              row.kind == kind && row.name.toLowerCase() == name.toLowerCase(),
        )) {
          throw const FormatException(
            'A category with that name already exists.',
          );
        }
        await db
            .into(db.categories)
            .insert(
              CategoriesCompanion.insert(
                id: const Uuid().v4(),
                name: name,
                kind: kind,
                iconName: 'label',
                colorValue: kind == 'expense' ? 0xFF0F766E : 0xFF059669,
                sortOrder: const Value(180),
              ),
            );
      });
    } on Object catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is FormatException
                  ? error.message
                  : 'Could not create the category.',
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Categories')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Add category'),
      ),
      body: categories.when(
        data: (items) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            for (final (kind, name) in [
              ('expense', 'Expenses'),
              ('income', 'Income'),
              ('transfer', 'Transfers'),
            ])
              if (items.any((item) => item.kind == kind)) ...[
                BlockTitle(name),
                Panel(
                  child: Column(
                    children: [
                      for (final category in items.where((c) => c.kind == kind))
                        ListTile(
                          minVerticalPadding: 10,
                          leading: Glyph(
                            categoryIcon(category.id, kind == 'income'),
                            color: Color(category.colorValue),
                          ),
                          title: Text(
                            category.name,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
          ],
        ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) =>
            const Center(child: Text('Could not load categories.')),
      ),
    );
  }
}
