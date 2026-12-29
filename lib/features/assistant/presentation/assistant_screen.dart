import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:money_matters/core/database/app_database.dart';
import 'package:money_matters/features/analytics/presentation/providers/analytics_providers.dart';
import 'package:money_matters/features/assistant/data/finance_assistant.dart';
import 'package:money_matters/shared/providers/database_provider.dart';

import 'package:money_matters/features/shell/presentation/finance_widgets.dart';

class AssistantScreen extends ConsumerStatefulWidget {
  const AssistantScreen({super.key});

  @override
  ConsumerState<AssistantScreen> createState() => _AssistantScreenState();
}

class _AssistantScreenState extends ConsumerState<AssistantScreen> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <({String role, String text})>[];
  var _busy = false;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _append(String role, String text) {
    setState(() => _messages.add((role: role, text: text)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.jumpTo(_scroll.position.maxScrollExtent);
      }
    });
  }

  Future<void> _send(String input) async {
    final question = input.trim();
    if (_busy || question.isEmpty) return;
    _input.clear();
    setState(() => _busy = true);
    _append('You', question);
    try {
      final result = await ref
          .read(financeAssistantProvider)
          .answer(question, ref.read(dateRangeProvider));
      if (!mounted) return;
      _append('On device', result.text);
      final settings = ref.read(assistantSettingsProvider).value;
      final provider = CloudProvider.values
          .where((value) => value.name == settings?.provider)
          .firstOrNull;
      if (settings?.cloudEnabled != true ||
          provider == null ||
          result.aggregates.isEmpty) {
        return;
      }
      final send = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            'Ask ${provider == CloudProvider.openai ? 'OpenAI' : 'Gemini'}?',
          ),
          content: const Text(
            'Send this question and the calculated totals for a cloud explanation. Remove personal details from your question before sharing. Your provider may charge for the request.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Keep on device'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Send to provider'),
            ),
          ],
        ),
      );
      if (send != true || !mounted) return;
      final key = await assistantKeyStorage.read(key: assistantKey(provider));
      if (key == null || settings?.model == null) {
        throw const FormatException('Check your cloud provider settings.');
      }
      final explanation = await ProviderExplanation(provider)
          .explain(settings!.model!, key, question, result.aggregates);
      if (mounted) _append('Cloud explanation', explanation);
    } on Object {
      if (mounted) {
        _append(
          'Assistant',
          'This request could not be completed. Try again or check your cloud settings.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(assistantSettingsProvider);
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Assistant'),
        actions: [
          IconButton(
            tooltip: 'Clear chat',
            onPressed: _messages.isEmpty || _busy
                ? null
                : () => setState(_messages.clear),
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(20),
                children: [
                  if (_messages.isEmpty) ...[
                    const Align(
                      alignment: Alignment.centerLeft,
                      child: Glyph(Icons.auto_awesome_outlined),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Ask about your money',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Answers use your ledger and the date range selected in Home.',
                    ),
                    const SizedBox(height: 16),
                    Panel(
                      child: Column(
                        children: [
                          for (final prompt in [
                            'Summarize this month',
                            'Compare food spending with last month',
                            'How are my budgets doing?',
                            'Show recurring payments',
                          ])
                            ListTile(
                              title: Text(
                                prompt,
                                style: Theme.of(context).textTheme.titleSmall,
                              ),
                              trailing: const Icon(
                                Icons.north_east_rounded,
                                size: 18,
                              ),
                              onTap: () => _send(prompt),
                            ),
                        ],
                      ),
                    ),
                  ],
                  for (final item in _messages)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: item.role == 'You'
                              ? colors.primaryContainer
                              : colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.role,
                                style: Theme.of(context).textTheme.labelLarge,
                              ),
                              const SizedBox(height: 6),
                              SelectableText(item.text),
                            ],
                          ),
                        ),
                      ),
                    ),
                  if (_busy) const LinearProgressIndicator(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      maxLength: 500,
                      textInputAction: TextInputAction.send,
                      decoration: const InputDecoration(
                        hintText: 'Ask a question',
                        counterText: '',
                      ),
                      onSubmitted: _send,
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: 'Send question',
                    onPressed: _busy ? null : () => _send(_input.text),
                    icon: const Icon(Icons.send_outlined),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class AssistantSettingsScreen extends ConsumerWidget {
  const AssistantSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('Assistant settings')),
    body: ref
        .watch(assistantSettingsProvider)
        .when(
          data: (settings) => _AssistantSettingsForm(initial: settings),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) =>
              const Center(child: Text('Could not load assistant settings.')),
        ),
  );
}

class _AssistantSettingsForm extends ConsumerStatefulWidget {
  const _AssistantSettingsForm({required this.initial});
  final AiSetting initial;

  @override
  ConsumerState<_AssistantSettingsForm> createState() =>
      _AssistantSettingsFormState();
}

class _AssistantSettingsFormState
    extends ConsumerState<_AssistantSettingsForm> {
  late var _provider = widget.initial.provider == 'gemini'
      ? CloudProvider.gemini
      : CloudProvider.openai;
  late var _enabled = widget.initial.cloudEnabled;
  late var _learning = widget.initial.onDeviceEnabled;
  late final _model = TextEditingController(text: widget.initial.model ?? '');
  final _key = TextEditingController();
  var _busy = false;

  @override
  void dispose() {
    _model.dispose();
    _key.dispose();
    super.dispose();
  }

  Future<void> _save({bool forget = false}) async {
    final db = ref.read(databaseProvider);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final model = _model.text.trim();
      if (forget) {
        for (final provider in CloudProvider.values) {
          await assistantKeyStorage.delete(key: assistantKey(provider));
        }
        _key.clear();
        if (mounted) setState(() => _enabled = false);
      }
      if (_enabled &&
          (!RegExp(r'^[A-Za-z0-9_.-]{1,100}$').hasMatch(model) ||
              (_key.text.trim().isEmpty &&
                  await assistantKeyStorage.read(
                        key: assistantKey(_provider),
                      ) ==
                      null))) {
        messenger.showSnackBar(
          const SnackBar(
            content: Text('Enter a valid model ID and provider API key.'),
          ),
        );
        return;
      }
      if (_key.text.trim().isNotEmpty) {
        await assistantKeyStorage.write(
          key: assistantKey(_provider),
          value: _key.text.trim(),
        );
        _key.clear();
      }
      await db
          .into(db.aiSettings)
          .insertOnConflictUpdate(
            AiSettingsCompanion(
              id: const Value(1),
              provider: Value(_provider.name),
              model: Value(model),
              cloudEnabled: Value(!forget && _enabled),
              onDeviceEnabled: Value(_learning),
            ),
          );
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Assistant settings saved.')),
        );
      }
    } on Object {
      if (mounted) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Could not save assistant settings.')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Learn from category corrections'),
        subtitle: const Text('Apply similar merchant labels on this device.'),
        value: _learning,
        onChanged: _busy ? null : (value) => setState(() => _learning = value),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Offer cloud explanations'),
        subtitle: const Text(
          'You approve each question before it leaves the device.',
        ),
        value: _enabled,
        onChanged: _busy ? null : (value) => setState(() => _enabled = value),
      ),
      if (_enabled) ...[
        const SizedBox(height: 12),
        DropdownButtonFormField<CloudProvider>(
          initialValue: _provider,
          decoration: const InputDecoration(labelText: 'Provider'),
          items: const [
            DropdownMenuItem(
              value: CloudProvider.openai,
              child: Text('OpenAI'),
            ),
            DropdownMenuItem(
              value: CloudProvider.gemini,
              child: Text('Google Gemini'),
            ),
          ],
          onChanged: _busy
              ? null
              : (value) {
                  if (value != null) {
                    setState(() {
                      _provider = value;
                      _model.clear();
                      _key.clear();
                    });
                  }
                },
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _model,
          decoration: const InputDecoration(labelText: 'Provider model ID'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _key,
          autocorrect: false,
          enableSuggestions: false,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: 'API key',
            helperText: 'Leave blank to keep the saved key.',
          ),
        ),
      ],
      const SizedBox(height: 24),
      FilledButton(
        onPressed: _busy ? null : () => _save(),
        child: const Text('Save settings'),
      ),
      TextButton(
        onPressed: _busy ? null : () => _save(forget: true),
        child: const Text('Remove saved API keys'),
      ),
    ],
  );
}
