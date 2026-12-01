import 'dart:io';

import 'package:flutter/material.dart';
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
          Text('Appearance', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          DropdownButtonFormField<ThemeMode>(
            initialValue: mode,
            key: ValueKey(mode),
            decoration: const InputDecoration(labelText: 'Theme'),
            items: const [
              DropdownMenuItem(
                value: ThemeMode.system,
                child: Text('Follow Android'),
              ),
              DropdownMenuItem(value: ThemeMode.light, child: Text('Light')),
              DropdownMenuItem(value: ThemeMode.dark, child: Text('Dark')),
            ],
            onChanged: (mode) async {
              if (mode == null) return;
              try {
                await ref.read(themePreferenceProvider.notifier).select(mode);
              } on Object {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Could not save appearance preference.'),
                    ),
                  );
                }
              }
            },
          ),
          const SizedBox(height: 24),
          const ListTile(
            contentPadding: EdgeInsets.zero,
            leading: Icon(Icons.currency_rupee),
            title: Text('Ledger currency'),
            subtitle: Text('Indian rupee (INR)'),
          ),
        ],
      ),
    );
  }
}
