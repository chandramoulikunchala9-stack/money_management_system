# Import and review money activity

Open **Home → Import** or **More → Import & sync**. Each source is optional. You can use the ledger offline and enter a payment manually under **Activity → Add**.

## Choose a source

| Source | What it reads | When it runs |
| --- | --- | --- |
| Bank SMS | Android inbox and incoming bank alerts after permission | A manual scan pages through history. Later launches and resumes catch up. An active Flutter engine can also process incoming messages. |
| App notifications | New alerts from the selected supported banking, UPI and email apps | After app selection and Android notification access. Pending alerts are processed while running or on the next open. |
| Gmail | Matching English payment alerts in a Google mailbox | The first connection and manual sync search the last 30 days. Opening or resuming the app checks for new alerts after 15 minutes since a successful sync. |
| Paste email alert | Text you paste from any email provider | One alert at a time. Remove personal details and verification codes first. |
| Bank statement | Selected entries from a bank CSV or a text-based PDF | After choosing a file and account, reviewing the rows and tapping **Match entries**. |

For the most reliable account match, set up **Accounts** with the institution and last four digits. Set the opening balance as of the start of the history you plan to import. A current balance used together with prior transactions will count those amounts twice. Compare your closing balance with the bank's statement after reviewing the import.

## New payee prompts

Open **Import & sync → Payment categories**. **Ask for new payees** opens a category sheet for recent payments with an identifiable payee. **Remember this payee** stores a local rule for a normalized merchant name or exact UPI address. Turn it off to choose for this payment only. Learning also respects the switch in **Assistant settings**. Choosing a category never approves a transaction that still needs review.

To get a reminder while the app is closed, choose **Background reminders** and allow Android notifications. Tap the notification and unlock the ledger to choose a category. The reminder omits the amount and payee. Recent imports are eligible for one hour. The app skips ambiguous duplicates, failed payments, transfers, withdrawals and card settlements. An unidentified UPI payment may still need its bank chosen.

The Android receiver and notification listener signal new events. A short [Android job](https://developer.android.com/reference/android/app/job/JobService) handles a payment when the app engine is absent. SMS processing requires a completed initial scan and permission. A job checks recent SMS and drains selected app alerts. The normal startup scan covers gaps. Android controls job scheduling, [notification permission](https://developer.android.com/develop/ui/views/notifications/notification-permission) and [background screen launches](https://developer.android.com/guide/components/activities/background-starts). Delivery may be delayed by battery settings or force-stop. Direct Gmail sync still runs on launch or resume.

## Correct earlier data

- Grant SMS access, then choose **Recheck earlier SMS**. This reads the inbox locally and checks earlier automatic SMS entries that still have matching source fingerprints. Questionable entries leave confirmed totals pending review. Review the amount, transaction direction and account before choosing **Approve**, **Edit** or **Exclude**. This action preserves the original entries and skips edited or independently corroborated payments. It cannot check deleted SMS messages or repair a separate installation.
- An AutoPay registration, scheduled debit, loan offer or payment request alone is insufficient to record an expense. Verify actual posted debits and credits against a bank statement. A loan disbursement can be a genuine credit even though it is borrowed money.
- For a debit card with different last digits from the bank account, use **Review imports → Choose account**. Select the linked bank and enable **Remember this account** if offered. The mapping is limited to the recognized bank, instrument and suffix. It stays on this device. Archived accounts cannot receive new automatic entries.

## Review and accuracy

- The local ledger stores extracted fields, fingerprints, and source links. Open a transaction to see all linked sources.
- A repeated alert fingerprint is ignored. A unique compatible transaction with the same reference, amount and direction within three days can share one ledger entry. Closely timed cross-source alerts may also match when their merchant and account agree.
- **Review imports** keeps uncertain entries outside totals. Email-only entries require review. Compare the amounts, direction, date, account and reference. **Link to this entry** combines the evidence. **Keep both** posts a distinct payment. **Choose account** opens the editor for an unassigned entry.
- Verify card bill payments and ATM withdrawals as transfers. Use **Match entries** when both sides exist or **Record transfer** to create the missing counterpart. Undoing the transfer restores prior review state.
- Pending and failed entries stay out of totals. A confirmed bank reversal can remove the matching debit from totals. A full linked refund reduces spending in the period the refund arrived. An unlinked refund is a credit.
- Alerts are incomplete when the bank sends no message, text is hidden or a format is unsupported. Recognition uses deterministic patterns for INR and English wording. The statement preview helps check omissions. It does not guarantee a complete bank reconciliation.

## Bank files

Bank CSV amounts are in rupees. Use UTF-8, a date, a description and either debit and credit columns or a single amount with a DR/CR column. A signed amount column named `Signed Amount` is also supported. Example with synthetic data follows.

```csv
Date,Description,Debit,Credit,Reference,Balance
01/12/2026,Salary,,50000.00,1234567001,50000.00
02/12/2026,Metro,250.00,,1234567002,49750.00
```

Use day-first dates or ISO dates. Separate debit and credit columns must have only one positive value per row. Where dates establish the order and adjacent rows include balances, differences are flagged. Verify flagged and skipped rows before saving. Money Matters exports use a separate **Backup and reports** path with integer `amount_paise`.

On Android, text extraction uses [PDFBox Android](https://github.com/TomRoush/PdfBox-Android). The file limit is 8 MiB and the PDF limit is 100 pages. Protected documents may ask for a password. Examples of supported extracted lines follow.

```text
01/12/2026 Salary 50,000.00 CR 50,000.00
02/12/2026 Metro 250.00 - 49,750.00
```

PDF rows must have a numeric date, description, and unambiguous amount and direction. Multi-line layouts, images, scanned pages and some column arrangements cannot be read reliably. Use a bank CSV when the preview is incomplete.

## Enable Gmail for a build

The Android application uses [Google Identity authorization](https://developer.android.com/identity/authorization) and the [Gmail messages API](https://developers.google.com/workspace/gmail/api/reference/rest/v1/users.messages/list). The project owner needs to complete these steps in their Google Cloud project.

1. Enable the Gmail API. Configure Google Auth Platform branding, audience and test users.
2. Add the read-only scope `https://www.googleapis.com/auth/gmail.readonly`. This grants mailbox-wide read access. The app searches for financial keywords and parses message text locally. Review the [restricted scope requirements](https://developers.google.com/workspace/gmail/api/auth/scopes) before public distribution.
3. Register an Android OAuth client for `com.moneymatters.money_matters` using the SHA-1 signing certificate fingerprint. The debug APK built on this workstation on 20 December 2026 uses `BB:77:E4:6E:9F:27:27:C7:2B:6F:74:FA:61:16:F2:D4:DE:E3:C4:FB`. Confirm the fingerprint for each build with `apksigner verify --print-certs app-debug.apk`. Register the relevant release or Play app-signing certificate separately. Keep signing keys and OAuth secrets out of the repository.
4. On an Android device with Google Play services, choose **Gmail → Continue to Google** and select a test account. Check one debit and one credit. Verify that the same payment from SMS and Gmail appears once with both sources. Test cancellation and revocation.
5. **Stop sync** clears the app's Gmail checkpoint. Revoke the Google grant through **Google access** or [Google Account connections](https://myaccount.google.com/connections). Existing ledger entries remain.

Direct mailbox sync only supports Gmail. For other providers use a supported email app's notifications or paste an alert.

## Device checks

Test with an isolated account and synthetic messages. Verify permission denial, app restart, a repeated notification, a pending-to-posted payment, a statement import and an encrypted backup round trip. The [Android notification listener](https://developer.android.com/reference/android/service/notification/NotificationListenerService) receives new notifications after access is granted. The app checks selected package names before reading text. Deselecting a package clears its pending alerts. Device settings and hidden notification content can limit delivery.

Automated checks live in `test/features/multi_source_test.dart`, `test/features/import_ui_test.dart` and the ledger regression tests. They use generated fixtures and a mock HTTP client. See the [Android release guide](ANDROID_RELEASE.md) for the isolated handset test and production checklist.
