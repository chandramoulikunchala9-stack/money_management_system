import 'dart:io';

import 'package:money_matters/features/shell/presentation/finance_widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final themePreferenceProvider =
    AsyncNotifierProvider<ThemePreference, ThemeMode>(ThemePreference.new);

class ThemePreference extends AsyncNotifier<ThemeMode> {
  static const _key = 'money_matters_theme_mode';
  final _storage = const FlutterSecureStorage();

  @override
  Future<ThemeMode> build() async {
    if (!Platform.isAndroid) return ThemeMode.system;
    final value = await _storage.read(key: _key);
    return ThemeMode.values.where((mode) => mode.name == value).firstOrNull ??
        ThemeMode.system;
  }

  Future<void> select(ThemeMode mode) async {
    await _storage.write(key: _key, value: mode.name);
    state = AsyncData(mode);
  }
}

class PreferencesScreen extends ConsumerWidget {
  const PreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themePreferenceProvider).value ?? ThemeMode.system;
    return Scaffold(
      appBar: AppBar(title: const Text('Preferences')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const BlockTitle('Appearance'),
          Panel(
            child: Column(
              children: [
                for (final (value, name, icon) in [
                  (
                    ThemeMode.system,
                    'Follow Android',
                    Icons.brightness_auto_outlined,
                  ),
                  (ThemeMode.light, 'Light', Icons.light_mode_outlined),
                  (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined),
                ])
                  ListTile(
                    minVerticalPadding: 14,
                    leading: Glyph(icon),
                    title: Text(
                      name,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    selected: mode == value,
                    trailing: Icon(
                      mode == value
                          ? Icons.check_circle_rounded
                          : Icons.circle_outlined,
                      color: mode == value
                          ? Theme.of(context).colorScheme.primary
                          : Theme.of(context).colorScheme.outlineVariant,
                    ),
                    onTap: () async {
                      try {
                        await ref
                            .read(themePreferenceProvider.notifier)
                            .select(value);
                      } catch (_) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Could not save appearance preference.',
                              ),
                            ),
                          );
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
          const BlockTitle('Currency'),
          const Panel(
            child: ListTile(
              minVerticalPadding: 14,
              leading: Glyph(Icons.currency_rupee),
              title: Text('Indian rupee'),
              subtitle: Text('INR · Indian number formatting'),
            ),
          ),
        ],
      ),
    );
  }
}
