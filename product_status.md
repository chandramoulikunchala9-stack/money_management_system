# Money Matters — Product Status

Last updated: 2026-12-20 (Asia/Kolkata)

## Current state

Android debug build verified with the SDK signing and manifest tools.
Static analysis is clean. All 78 Flutter tests pass, including the original
review regressions, multi-source matching, v1 database migration, and compact
and landscape navigation. Money Matters Preview installed alongside the original app. Live payment and notification delivery still need handset checks.

See [Import and review](docs/IMPORTS.md) for setup, supported formats and
the Android OAuth registration that direct Gmail sync requires.

## Architecture decisions

- Android-only Flutter application with Kotlin for SMS, notification access, Google authorization and PDF text extraction.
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
- [x] P2.2 Historical SMS scanning and cursor tests
- [x] P2.3 Bank-specific parsing rules
- [x] P2.4 Duplicate detection
- [x] P2.5 Automatic transaction categorization
- [ ] P2.6 Live SMS processing (implemented, handset check pending)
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

### Import and interface update

- [x] Multi-source matching, source history and uncertain payment review
- [x] SMS history pagination and Android notification queue
- [x] Gmail read-only integration and manual email alerts
- [x] Bank CSV and text PDF preview with running balance checks
- [x] Light and dark layouts, compact navigation and account restore
- [ ] Owner OAuth registration and live consent tests
- [ ] Real-device notification delivery and sample statement checks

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
| 2026-12-20 | Multi-source imports, ledger corrections and interface refresh | Flutter suite and debug build verified. Device checks pending. | Workspace |

## Payment accuracy

Loan offers, scheduling notices and mandate registrations are filtered before posting. The app supports an optional audit of old SMS, account links, local payee rules, an in-app category picker and event-triggered Android reminders. See [Import and review](docs/IMPORTS.md) for the opt-in controls.

## Next handoff

Run the isolated integration test on a connected Android target. The test uses
a separate application ID and an in-memory ledger. Validate each opt-in
source with synthetic alerts, then follow the [Android release guide](docs/ANDROID_RELEASE.md)
for device authentication, store permissions and production signing.
