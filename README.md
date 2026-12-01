# Money Matters

Money Matters is an offline-first personal finance app for Android. It keeps
an encrypted INR ledger, imports bank SMS alerts with permission, and tracks
spending, credit cards, budgets, recurring payments, and savings goals. The
assistant works offline, with optional OpenAI or Google Gemini explanations.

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
