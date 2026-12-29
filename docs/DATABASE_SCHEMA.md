# Database schema

Money Matters uses Drift over an encrypted SQLite3MultipleCiphers database.
The 256-bit database key is generated with `Random.secure`, stored through
Android secure storage, and applied before any schema access. The application
never writes the key to logs, preferences, exports, or source control.

## Version 2

The v1 upgrade keeps existing entries and defaults earlier evidence to
`source = sms`. Transactions gain `review_reason`, `possible_duplicate_id`
and `review_before_transfer`. The last field restores the prior review
state when a transfer is unlinked. Reads use amount/date, reference and
evidence linkage indexes. Statements, app notifications and emails reuse
the original evidence table. More than one source can link to one entry.

## Invariants

- Monetary values are integer paise. Floating point values are not stored.
- Foreign keys are enabled for every connection.
- Transaction dates, account/date, category/date, and SMS dates are indexed.
- `transactions.dedupe_key` and `sms_records.fingerprint` are unique.
- Failed, pending, excluded, transfers, and card settlements are represented
  explicitly so reports can avoid double counting.
- User secrets are not stored in `ai_settings`; provider keys use secure
  storage.

## Tables

| Table | Purpose |
| --- | --- |
| `accounts` | Bank, cash, wallet, and credit-card accounts |
| `transactions` | Canonical financial ledger |
| `categories` | System and user income/expense categories |
| `merchants` | Normalized merchant identity |
| `merchant_rules` | Deterministic categorization corrections |
| `sms_records` | Alert and statement fingerprints, source, parse state and ledger link |
| `budgets` | Periodic category spending limits |
| `recurring_transactions` | Subscriptions and repeating income/expense |
| `savings_goals` | Goal targets and saved amounts |
| `tags`, `transaction_tags` | User-defined ledger labels |
| `ai_settings` | Non-secret AI configuration |
| `app_settings` | Local application preferences |
| `sync_state` | SMS, Gmail and notification checkpoints |

Schema changes must increment `AppConstants.databaseSchemaVersion` and add a
tested Drift migration before release.

## Export and restore

The portable backup format stores a versioned ledger snapshot protected by
AES-256-GCM. Its key is derived from the backup passphrase using PBKDF2-SHA256
with a random salt. The snapshot excludes the device database key, API keys,
raw alerts, Android lock settings, OAuth tokens and sync checkpoints. Restore
validates the format and foreign keys in a transaction before committing.

CSV is a transaction interchange format. It imports ordinary debit, credit,
and refund rows, skips duplicate IDs, and skips paired transfers because their
account links require a full backup. CSV and PDF exports are readable files.
