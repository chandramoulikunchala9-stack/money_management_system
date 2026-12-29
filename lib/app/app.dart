import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/app/router.dart';
import 'package:money_matters/core/security/app_lock.dart';
import 'package:money_matters/core/theme/app_theme.dart';
import 'package:money_matters/features/settings/presentation/screens/preferences_screen.dart';

import 'package:money_matters/features/imports/presentation/category_prompt.dart';

class MoneyMattersBootstrap extends ConsumerWidget {
  const MoneyMattersBootstrap({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Money Matters',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ref.watch(themePreferenceProvider).value ?? ThemeMode.system,
      routerConfig: router,
      builder: (context, child) =>
          AppLockGate(child: CategoryPromptGate(child: child!)),
    );
  }
}
