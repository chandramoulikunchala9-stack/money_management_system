# SMS parsing and privacy

Money Matters reads the Android SMS inbox only after the user grants `READ_SMS`
and `RECEIVE_SMS`. Historical messages arrive through a MethodChannel and new
messages through a manifest BroadcastReceiver plus EventChannel. After the
first manual scan, app startup and resume scan from the last inbox checkpoint.
SMS bodies are processed in memory. See [Import and review](IMPORTS.md) for the separate encrypted queue used for app notifications.

## Pipeline

1. Normalize whitespace and fingerprint sender, body, and timestamp.
2. Reject OTP, verification, empty, promotional, and non-financial messages.
3. Identify amount, debit/credit/refund direction, status, bank, masked account,
   merchant, and reference using deterministic rules.
4. Reject exact SMS fingerprints and transaction-level dedupe keys.
5. Apply user merchant rules before built-in offline category keywords.
6. Resolve the account and match across sources before inserting atomically.
7. Hold uncertain accounts, possible duplicates and non-posted payments outside totals.

Message bodies and ignored alerts are discarded. For processed alerts, the
`sms_records` table keeps the sender, fingerprint, timestamps, parse state,
and ledger linkage.

## Financial rules

- OTPs never create a transaction.
- Pending, failed, and reversed records are excluded from totals.
- A full refund linked to a purchase reduces category spending.
- Duplicate alerts with the same bank/reference/amount/day/account/status do
  not create multiple ledger entries.
- Card purchases are expenses. Review card payments and ATM withdrawals as transfers.

## Validation

Parser fixtures cover HDFC, SBI, ICICI, Axis, Kotak, failed, pending, refund,
OTP, and duplicate cases. Production rollout still requires an anonymized
real-message corpus and the Google Play SMS permission declaration.
