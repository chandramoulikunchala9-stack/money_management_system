# Money Matters — Product Status

Last updated: 2026-12-01 (Asia/Calcutta)

## Current state

**Overall:** Core finance and advanced planning implemented. Android SMS verification remains open.

**Roadmap progress:** 26 / 39 tasks complete

**Active slice:** App lock, encrypted backup, exports, and Android release verification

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

- [ ] P2.1 Native Android SMS integration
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
- [ ] P5.2 Biometric authentication
- [ ] P5.3 Local backup and restore
- [ ] P5.4 CSV import and export
- [ ] P5.5 PDF financial reports
- [ ] P5.6 Privacy controls

### Phase 6 — Testing & Production Release

- [ ] P6.1 Unit and integration testing
- [ ] P6.2 Real bank SMS format testing
- [ ] P6.3 Performance optimization
- [ ] P6.4 Google Play permission declaration
- [x] P6.5 Privacy policy draft
- [ ] P6.6 Signed release APK / AAB

## Known external gates

- A public Play Store release needs the owner’s Play Console account, SMS/Call
  Log permission declaration approval, signing/upload key, and listing assets.
- Parser accuracy beyond included fixtures needs an anonymized real-bank SMS
  corpus supplied or verified by the owner.
- On-device classification uses confidence-gated merchant token matching
  from the user's corrections. A separate LiteRT model is not packaged.
- Live cloud requests require the owner's provider credentials. Flutter tests
  verify the local answer and aggregate-only payload construction.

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
| 2026-12-01 | Android release configuration, Play Console declaration guide, and privacy policy | Prepared. Store submission and signing require publisher inputs. | this commit |

## Next handoff

Verify inbox permissions, scanning, and broadcast delivery on Android.
SQLite dependency update cleared the reported asset checksum error. A later
Gradle build hit a native JVM memory allocation error. Retry with the smaller
Gradle heap and worker cap. ADB reported no connected Android target.
Finish and check app lock, data exports, and encrypted backup.
