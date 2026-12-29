import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

typedef LockState = ({bool enabled, bool locked});
final appLockProvider = AsyncNotifierProvider<AppLock, LockState>(AppLock.new);

class AppLock extends AsyncNotifier<LockState> {
  static const _key = 'require_device_unlock';
  final _storage = const FlutterSecureStorage();
  final _auth = LocalAuthentication();
  bool _authenticating = false;

  @override
  Future<LockState> build() async {
    final enabled =
        Platform.isAndroid && await _storage.read(key: _key) == 'true';
    return (enabled: enabled, locked: enabled);
  }

  Future<bool> _verify(String reason) async {
    if (_authenticating) return false;
    _authenticating = true;
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } finally {
      _authenticating = false;
    }
  }

  Future<bool> setEnabled(bool enabled) async {
    if (!await _verify('Confirm your identity to change app lock')) {
      return false;
    }
    await _storage.write(key: _key, value: enabled.toString());
    state = AsyncData((enabled: enabled, locked: false));
    return true;
  }

  Future<bool> unlock() async {
    if (!await _verify('Unlock your Money Matters ledger')) return false;
    state = const AsyncData((enabled: true, locked: false));
    return true;
  }

  void lockIfEnabled() {
    if (!_authenticating && state.value?.enabled == true) {
      state = const AsyncData((enabled: true, locked: true));
    }
  }
}

class AppLockGate extends ConsumerStatefulWidget {
  const AppLockGate({required this.child, super.key});
  final Widget child;

  @override
  ConsumerState<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends ConsumerState<AppLockGate> {
  AppLifecycleListener? _lifecycle;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      onHide: () {
        ref.read(appLockProvider.notifier).lockIfEnabled();
      },
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  Future<void> _unlock() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(appLockProvider.notifier).unlock();
    } on Object {
      if (mounted) {
        setState(
          () => _error =
              'Could not unlock. Check your Android screen lock and try again.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!Platform.isAndroid) return widget.child;
    final state = ref.watch(appLockProvider);
    final blocked = state.value?.locked != false;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: blocked,
          child: ExcludeFocus(excluding: blocked, child: widget.child),
        ),
        if (blocked)
          Scaffold(
            body: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: state.isLoading
                      ? const CircularProgressIndicator()
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.lock_outline, size: 40),
                            const SizedBox(height: 20),
                            Text(
                              'Money Matters',
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 12),
                            if (state.hasError)
                              OutlinedButton(
                                onPressed: () =>
                                    ref.invalidate(appLockProvider),
                                child: const Text('Retry security check'),
                              )
                            else
                              FilledButton(
                                onPressed: _busy ? null : _unlock,
                                child: const Text('Unlock'),
                              ),
                            if (_error != null)
                              Text(_error!, textAlign: TextAlign.center),
                          ],
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
