# Money Matters

Money Matters is an offline-first personal finance app for Android. It keeps
an encrypted INR ledger, imports bank alerts and statements with permission, and tracks
spending, credit cards, budgets, recurring payments, and savings goals. The
assistant works offline, with optional OpenAI or Google Gemini explanations.

Use **More → Import & sync** to choose SMS, supported app notifications,
Gmail, pasted alerts or a bank CSV or PDF. **Review imports** keeps uncertain
matches outside confirmed balances. Direct Gmail sync requires the owner's
Android OAuth registration. See the [import guide](docs/IMPORTS.md) for
setup, example files and matching behavior.

## Development

```powershell
flutter pub get
flutter analyze
flutter test
flutter run
```

Regenerate the checked-in Drift code with `dart run build_runner build` after
schema changes. Android SDK, a supported JDK, and Flutter 3.47.5 were used for
development.

See [product_status.md](product_status.md) for the feature checklist,
verification results, and agent handoff. The
[Android release guide](docs/ANDROID_RELEASE.md) covers device checks,
restricted SMS permissions, and production signing.
