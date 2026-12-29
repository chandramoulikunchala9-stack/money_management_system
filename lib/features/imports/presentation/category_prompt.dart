import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_matters/app/router.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/core/security/app_lock.dart' show appLockProvider;
import 'package:money_matters/core/utils/money_formatter.dart';
import 'package:money_matters/features/categories/presentation/providers/category_providers.dart';
import 'package:money_matters/features/imports/data/category_prompts.dart';
import 'package:money_matters/features/imports/data/source_sync.dart';
import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

class CategoryPromptGate extends ConsumerStatefulWidget {
  const CategoryPromptGate({required this.child, super.key});
  final Widget child;
  @override
  ConsumerState<CategoryPromptGate> createState() => _PromptState();
}

class _PromptState extends ConsumerState<CategoryPromptGate> {
  late final AppLifecycleListener lifecycle;
  bool showing = false;
  bool get visible =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
  String? notified;
  @override
  void initState() {
    super.initState();
    lifecycle = AppLifecycleListener(onResume: refresh, onHide: refresh);
    ref.listenManual(
      categoryPromptsProvider,
      (_, next) => refresh(),
      fireImmediately: true,
    );
    ref.listenManual(appLockProvider, (_, next) => refresh());
  }

  @override
  void dispose() {
    lifecycle.dispose();
    super.dispose();
  }

  void refresh() {
    if (!mounted) return;
    final item = ref.read(categoryPromptsProvider).value?.firstOrNull;
    if (!visible || item == null) {
      if (Platform.isAndroid && item?.id != notified) {
        notified = item?.id;
        unawaited(
          importChannel
              .invokeMethod<void>('categoryNotice', item != null)
              .catchError((Object _) {}),
        );
      }
      return;
    }
    if (showing || ref.read(appLockProvider).value?.locked != false) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_present());
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  Future<void> _present() async {
    if (!visible ||
        showing ||
        ref.read(appLockProvider).value?.locked != false) {
      return;
    }
    final item = ref.read(categoryPromptsProvider).value?.firstOrNull;
    final ctx = rootNavigatorKey.currentState?.overlay?.context;
    if (item == null || ctx == null || !ctx.mounted) return;
    showing = true;
    notified = null;
    if (Platform.isAndroid) {
      unawaited(
        importChannel
            .invokeMethod<void>('categoryNotice', false)
            .catchError((Object _) {}),
      );
    }
    final prompts = CategoryPrompts(ref.read(databaseProvider));
    try {
      final choice =
          await showModalBottomSheet<({String category, bool remember})>(
            context: ctx,
            useRootNavigator: true,
            useSafeArea: true,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (context) => CategoryPrompt(item),
          );
      if (!mounted) return;
      if (choice == null) {
        await prompts.skip(item.id);
      } else {
        await prompts.choose(
          item.id,
          choice.category,
          remember: choice.remember,
        );
      }
    } catch (_) {
      if (ctx.mounted) {
        ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
          const SnackBar(
            content: Text('Payment changed. Check the entry in Activity.'),
          ),
        );
      }
      return;
    } finally {
      showing = false;
    }
    if (mounted) ref.invalidate(categoryPromptsProvider);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class CategoryPrompt extends ConsumerStatefulWidget {
  const CategoryPrompt(this.item, {super.key});
  final Transaction item;
  @override
  ConsumerState<CategoryPrompt> createState() => _PickCategory();
}

class _PickCategory extends ConsumerState<CategoryPrompt> {
  bool remember = true;
  late final Future<bool> learning;
  @override
  void initState() {
    super.initState();
    final db = ref.read(databaseProvider);
    learning = db
        .select(db.aiSettings)
        .getSingle()
        .then((s) => s.onDeviceEnabled);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final theme = Theme.of(context);
    final categories = ref.watch(categoriesProvider);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * .80,
        ),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
          children: [
            Text('Choose a category', style: theme.textTheme.titleLarge),
            const SizedBox(height: 12),
            Panel(
              inset: 14,
              child: Row(
                children: [
                  const Glyph(Icons.north_east_rounded),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.description,
                          style: theme.textTheme.titleMedium,
                        ),
                        Text(
                          MoneyFormatter.format(-item.amountPaise),
                          style: theme.textTheme.titleLarge,
                        ),
                        if (item.needsReview)
                          const Text(
                            'You still need to confirm this entry in Review imports.',
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            FutureBuilder<bool>(
              future: learning,
              builder: (ctx, s) => SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Remember this payee'),
                subtitle: Text(
                  s.data == false ? 'Learning is off in Assistant settings.' : 'Apply this category to future payments to the same payee.',
                ),
                value: remember && s.data != false,
                onChanged: s.data == true
                    ? (v) => setState(() => remember = v)
                    : null,
              ),
            ),
            ...categories.when(
              data: (rows) => [
                for (final c in rows.where((c) => c.kind == 'expense'))
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Glyph(
                      categoryIcon(c.id, false),
                      color: Color(c.colorValue),
                    ),
                    title: Text(c.name),
                    trailing: c.id == item.categoryId
                        ? Text('Suggested', style: theme.textTheme.labelMedium)
                        : null,
                    onTap: () => Navigator.pop(context, (
                      category: c.id,
                      remember: remember,
                    )),
                  ),
              ],
              loading: () => [const LinearProgressIndicator()],
              error: (_, _) => [const Text('Could not load categories.')],
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Skip this payment'),
            ),
          ],
        ),
      ),
    );
  }
}
