# Money Matters — Product Status

Last updated: 2026-12-01 (Asia/Calcutta)

## Current state

**Overall:** App features are implemented. Android device and release verification are in progress.

**Roadmap progress:** 32 / 39 tasks complete

**Active slice:** Isolated Android integration test and release verification

This file is the handoff source for other agents. Update it in the same commit
as every completed feature. A task is complete only when its implementation,
tests, documentation, and static analysis pass.

## Architecture decisions

- Android-only Flutter application; Kotlin is used for SMS platform code.
- Feature-first Clean Architecture with Riverpod providers and GoRouter.
- Drift/SQLite is the local source of truth; money is stored in integer paise.
- The core product is offline-first. Cloud AI is optional and disabled by
  default.
- Secrets and the database key live in Android secure storage, never source.
- Material 3 compact navigation bar / expanded navigation rail.

## Roadmap checklist

### Phase 1 — Foundation & Core Finance

- [x] P1.1 Flutter project initialization
- [x] P1.2 Clean Architecture setup
- [x] P1.3 Theme and navigation
- [x] P1.4 SQLite database integration
- [x] P1.5 Transaction CRUD
- [x] P1.6 Bank account management
- [x] P1.7 Dashboard and date filters
- [x] P1.8 Basic financial analytics

### Phase 2 — SMS Intelligence

- [x] P2.1 Native Android SMS integration and APK packaging
- [ ] P2.2 Historical SMS scanning
- [x] P2.3 Bank-specific parsing rules
- [x] P2.4 Duplicate detection
- [x] P2.5 Automatic transaction categorization
- [ ] P2.6 Live SMS processing
- [x] P2.7 Transaction review workflow

### Phase 3 — Advanced Finance Management

- [x] P3.1 Monthly budgets
- [x] P3.2 Recurring payments
- [x] P3.3 Credit card tracking
- [x] P3.4 Internal transfer reconciliation
- [x] P3.5 Savings goals
- [x] P3.6 Advanced analytics

### Phase 4 — Hybrid AI Integration

- [x] P4.1 AI provider abstraction
- [x] P4.2 On-device classification
- [x] P4.3 Cloud AI configuration
- [x] P4.4 Financial assistant chat
- [x] P4.5 Approved analytics tools
- [x] P4.6 AI-generated financial insights

### Phase 5 — Security & Data Management

- [x] P5.1 Database encryption
- [ ] P5.2 Biometric authentication (implemented, device authentication check pending)
- [x] P5.3 Local backup and restore
- [x] P5.4 CSV import and export
- [x] P5.5 PDF financial reports
- [x] P5.6 Privacy controls

### Phase 6 — Testing & Production Release

- [ ] P6.1 Unit and integration testing
- [ ] P6.2 Real bank SMS format testing
- [x] P6.3 Performance optimization (SQLite balance aggregation, bounded file reads, background SMS and backup work)
- [ ] P6.4 Google Play permission declaration
- [x] P6.5 Privacy policy draft
- [ ] P6.6 Signed release APK / AAB

## Known external gates

- A public Play Store release needs the owner’s Play Console account, SMS
  permission declaration approval, signing/upload key, listing assets, and a
  public privacy policy URL with a publisher contact.
- Parser accuracy beyond included fixtures needs an anonymized real-bank SMS
  corpus supplied or verified by the owner.
- On-device classification uses confidence-gated merchant token matching
  from the user's corrections. A separate LiteRT model is not packaged.
- Live cloud requests require the owner's provider credentials. Flutter tests
  verify the local answer and aggregate-only payload construction.
- Real SMS inbox/broadcast checks and device authentication require consented
  Android interaction. The app processes live SMS while its Flutter engine
  runs and catches up from its scan checkpoint when reopened.

## Work log

| Date | Feature | Status | Commit |
| --- | --- | --- | --- |
| 2026-12-01 | Foundation, architecture, theme, navigation | Complete | `48afdf3` |
| 2026-12-01 | Drift schema, defaults, and SQLite encryption | Complete | `d6caa3f` |
| 2026-12-01 | Account management and transaction CRUD | Complete | `0ce5bfc` |
| 2026-12-01 | Live dashboard, date filters, and analytics | Complete | `2268f8d` |
| 2026-12-01 | SMS parsing, import, categorization, and review | Flutter tests pass. Native APK and handset verification pending. | `4907c7e` |
| 2026-12-01 | Budgets, goals, recurring suggestions, card tracking, transfers, and month comparison | Repository tests pass. | `97e76aa` |
| 2026-12-01 | Assistant, approved aggregates, local classification, and opt-in cloud explanations | Local tests pass. Provider requests require a user API key. | `48e3860` |
| 2026-12-01 | Android release configuration, Play Console declaration guide, and privacy policy | Prepared. Store submission and signing require publisher inputs. | `db2e851` |
| 2026-12-01 | App lock, privacy controls, category creation, encrypted backup, CSV, PDF, and balance optimization | File and finance tests pass. Android lock prompt remains to be verified. | this commit |

## Next handoff

The Android debug APK built and its signature and SMS permissions were
verified with Android build tools. ADB detected a connected Android phone.
The isolated integration test uses a separate application ID and an in-memory
ledger. Run it before the final debug rebuild. See
[Android release guide](docs/ANDROID_RELEASE.md) for consented SMS, biometric,
and production signing checks.


## Phase 7 — Multi-source tracking (2026-12-03)

- [ ] Conservative UPI notification parser and evidence matching implemented; unit tests added, execution pending.
- [ ] Native notification listener, explicit opt-in and secure capture lifecycle.
- [ ] Persistent evidence, account mapping and cross-source reconciliation integration.
- [ ] Statement import adapters and review UI.
- [ ] Android device verification, regression tests and release build.

Initial audit: SMS deduplication is source-specific; CSV expects the app export format; account matching without a masked number may be ambiguous. Do not post notification candidates automatically until account mapping and reconciliation are integrated. Existing ledger behavior is unchanged. No tests have been executed in this development session.

### Offline source scope update

Bank and UPI statement row normalization and regression tests added. These are domain primitives only; file mapping, preview, persistence and reconciliation wiring remain pending. Email scope is user-initiated local import, not mailbox sync; implementation pending. Account Aggregator and direct bank APIs deferred. No build or test execution verified.

### Six-source integration update

Android allowlisted notification listener and review screen added; confirmed candidates are written to the existing encrypted ledger with conservative duplicate blocking. Bank and UPI CSV import and pasted email alert extraction now share the review screen. CSV requires date (YYYY-MM-DD), debit, credit, optional reference. Existing SMS and manual entry preserved. Local import unit tests added. Remaining: persistent encrypted candidate queue, full bidirectional reconciliation with SMS, native statement formats/PDF/Excel, real-world email templates, device/build verification. No automated tests or APK build executed. Phase 7 remains incomplete; draft PR only.

### Device testing handoff

Extended notification package candidates to BHIM, Amazon, SBI, ICICI, Axis and HDFC; identifiers and notification formats require physical device verification. Added native payment-word filtering and account display on review. Test all six sources, repeat imports, SMS arriving after notification confirmation, same-value distinct payments, permission revocation, process death and app lock. Known gaps: temporary notification queue, no PDF/XLSX adapters, no mailbox sync, no complete reverse reconciliation. Run flutter pub get, flutter analyze, flutter test and flutter build apk --debug before marking ready. Main untouched.
