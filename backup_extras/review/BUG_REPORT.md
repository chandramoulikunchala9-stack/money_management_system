# Money Matters bug review

20 December 2026 · Working tree at `a8ddd4b` · Flutter 3.50.1

**Start with the edit forms and SMS imports.** A second save can overwrite a corrected amount. The importer can enter a balance as a debit, reverse the direction of a payment or count a payment reminder as spending. These changes reach the stored ledger and can affect multiple reports.

The project's 22 tests passed. I wrote 25 separate checks that reproduce the 21 findings below. Some test the same problem through different paths. Each check asserts the expected behavior, so the failures are reproducible on the reviewed version. The checks use synthetic messages and in-memory databases. They do not measure how often these inputs occur in real bank alerts.

## Highest priority

### 1. Editing twice can undo a saved change

Open a ₹100 expense, change it to ₹250 and save. The database contains ₹250, but the details screen still shows ₹100. Edit just the description and save. The database goes back to ₹100. A separate account test also returned the old name after a successful rename.

The two detail providers cache one database read per ID. Saves never refresh that read. Make detail views observe the current row or invalidate the affected providers after writes, transfer changes and restores. Keep an in-progress edit separate from live refreshes.

[Transaction provider](../money_management_system/lib/features/transactions/presentation/providers/transaction_providers.dart#L33) · [Account provider](../money_management_system/lib/features/accounts/presentation/providers/account_providers.dart#L15) · [Save path](../money_management_system/lib/features/transactions/presentation/screens/transaction_form_screen.dart#L111) · [Widget reproduction](edit_review_test.dart#L12) · [Provider checks](ledger_review_test.dart#L79)

### 2. An available balance can become the payment amount

Import `Available balance Rs.20000. Rs.450 debited from a/c XX1234 to SWIGGY. Ref 123456789.` Spending increases by **₹20,000**. The parser takes the first currency match. Associate the amount with the debit or credit phrase, exclude balance fields and flag ambiguous messages for review.

[Amount selection](../money_management_system/lib/features/sms_intelligence/domain/services/bank_sms_parser.dart#L77) · [Check](ledger_review_test.dart#L309)

### 3. A debit can increase the user's balance

Import `Rs.450 debited from HDFC account XX1234 and credited to SWIGGY. Ref 123456789.` The importer posts ₹450 as income without review. The result is ₹900 above the correct balance. The parser gives any occurrence of “credited” priority over “debited”. Determine which action refers to the user's account or request review.

[Direction selection](../money_management_system/lib/features/sms_intelligence/domain/services/bank_sms_parser.dart#L123) · [Check](ledger_review_test.dart#L163)

### 4. A reminder can create a posted expense

A reminder that a ₹5,000 payment to HDFC Bank is due on 20 December for card XX4321 added ₹5,000 to expenses. “Payment” alone matches the debit rule. A message defaults to posted when none of the failure, pending or reversal words match. Reject reminders and offers before looking for completed transactions.

[Debit rule](../money_management_system/lib/features/sms_intelligence/domain/services/bank_sms_parser.dart#L54) · [Status](../money_management_system/lib/features/sms_intelligence/domain/services/bank_sms_parser.dart#L95) · [Check](ledger_review_test.dart#L114)

### 5. A card purchase and its bill payment count twice

Create a card ending 4321. Import a ₹5,000 purchase on that card and a ₹5,000 bank debit to `HDFC CREDIT CARD BILL PAYMENT`. The two SMS messages produce **₹10,000 of expenses**. Recording a settlement manually as a transfer works. The incoming bank debit takes the ordinary expense path, and the matching screen needs a separate credit entry.

Recognize settlement candidates and let the user choose the card when the matching credit is missing. Keep the purchase as the only expense. Reconcile a later credit alert against the same settlement.

[Product rule](../money_management_system/devlopement_map.md#L277) · [SMS insert](../money_management_system/lib/features/sms_intelligence/data/services/sms_import_service.dart#L137) · [Matching logic](../money_management_system/lib/features/transactions/data/transfer_service.dart#L45) · [Check](ledger_review_test.dart#L122)

### 6. Reversals leave the original debit in the balance

Import a ₹450 debit and then a reversal with the same bank, account, amount and reference. The balance remains **−₹450**. The reversal is a separate excluded row. The original remains posted. The review screen disables approval for a reversed row and the edit form retains its status.

Offer to reconcile a matching reversal against the original debit and update both in one database transaction. Leave ambiguous matches for review.

[Deduplication and status](../money_management_system/lib/features/sms_intelligence/data/services/sms_import_service.dart#L254) · [Review actions](../money_management_system/lib/features/sms_intelligence/presentation/screens/sms_review_screen.dart#L99) · [Check](ledger_review_test.dart#L143)

### 7. CSV flags can turn failed or excluded rows into spending

Import a ₹125 expense with `status=FAILED` or a posted ₹125 expense with `excluded=true`. Each separately increases expenses by ₹125. The importer defaults unknown statuses to posted and only recognizes the exact exclusion value `1`. Normalize case and whitespace, accept documented boolean values and reject unrecognized nonempty fields with the row number.

[CSV parsing](../money_management_system/lib/features/data_management/data/transaction_files.dart#L154) · [Status check](ledger_review_test.dart#L106) · [Exclusion check](ledger_review_test.dart#L110)

### 8. CSV import can drop legitimate repeated payments

Import two ₹299 train tickets on one date with no IDs or times, one marked “Morning ticket” and one “Evening ticket”. The importer keeps one row and reports the other as a duplicate. Its generated ID ignores the notes. Preserve distinct rows in the same file and still prevent a second import of that file from doubling them.

[Generated ID](../money_management_system/lib/features/data_management/data/transaction_files.dart#L130) · [Check](ledger_review_test.dart#L343)

### 9. SMS account matching can choose the wrong account

Create two accounts at HDFC Bank. An alert with the bank, merchant and reference but no account digits posts to the first match without review. In a second test, an archived account's balance dropped by ₹450 after an alert matched its last digits. Archived accounts are hidden from the normal account list.

Require a unique eligible match before posting. Let the user resolve ambiguous or archived matches.

[Matching](../money_management_system/lib/features/sms_intelligence/data/services/sms_import_service.dart#L193) · [Visible accounts](../money_management_system/lib/features/accounts/data/repositories/drift_account_repository.dart#L15) · [Ambiguity check](ledger_review_test.dart#L295) · [Archive check](ledger_review_test.dart#L177)

### 10. Small timestamp differences can double a payment without a reference

Pass the same reference-free ₹450 message to the importer twice, 700 milliseconds apart. Both post, producing ₹900 of expenses. The fallback key contains the exact timestamp. The Android receiver and inbox reader obtain their timestamps from different fields. The test simulates the difference, without establishing how often a handset supplies different values.

Match likely repeats across both input paths and surface uncertain pairs for review so legitimate purchases are preserved.

[Fingerprint](../money_management_system/lib/features/sms_intelligence/domain/services/bank_sms_parser.dart#L61) · [Fallback](../money_management_system/lib/features/sms_intelligence/data/services/sms_import_service.dart#L255) · [Receiver](../money_management_system/android/app/src/main/kotlin/com/moneymatters/money_matters/SmsReceiver.kt#L18) · [Inbox](../money_management_system/android/app/src/main/kotlin/com/moneymatters/money_matters/SmsReader.kt#L30) · [Check](ledger_review_test.dart#L240)

## Reporting, import history and review

### 11. Scanning misses older messages with no warning

In a simulated inbox with 1,000 newer unrelated messages and one older bank alert, a manual scan, catch-up and second manual scan imported zero transactions. The first scan reads the newest 1,000 messages and sets the checkpoint to the scan time. Subsequent catch-up looks forward. The UI says “Scan complete”.

Page backward through older messages using the date and ID, or display the exact limit and offer a way to scan earlier history.

[Scan and checkpoint](../money_management_system/lib/features/sms_intelligence/data/services/sms_import_service.dart#L35) · [Native query](../money_management_system/android/app/src/main/kotlin/com/moneymatters/money_matters/SmsReader.kt#L18) · [Result text](../money_management_system/lib/features/sms_intelligence/presentation/screens/sms_intelligence_screen.dart#L161) · [Simulated inbox check](ledger_review_test.dart#L248)

### 12. ATM withdrawals appear as spending

An alert for ₹1,000 withdrawn at an ATM increased expenses by ₹1,000. The product brief calls for a transfer to Cash. The parser treats “withdrawn” as an expense. Identify cash withdrawals, confirm where the cash went and record a linked transfer.

[Product rule](../money_management_system/devlopement_map.md#L268) · [Debit rule](../money_management_system/lib/features/sms_intelligence/domain/services/bank_sms_parser.dart#L54) · [Check](ledger_review_test.dart#L157)

### 13. A full refund inflates both spending and income

A ₹450 purchase and matching ₹450 refund gave ₹450 of expenses, ₹450 of income and ₹0 net. Net cash flow is correct. Spending and budgets still include the purchase. The product brief calls for an adjustment to the original expense, while the SMS notes describe refunds as credits awaiting reconciliation. This is a gap between those two stages.

Apply a matched refund to the original spending category and budget. Preserve the original transaction and credit in the ledger.

[Product rule](../money_management_system/devlopement_map.md#L270) · [SMS notes](../money_management_system/docs/SMS_PARSING.md#L28) · [Analytics](../money_management_system/lib/features/analytics/data/repositories/drift_analytics_repository.dart#L88) · [Budgets](../money_management_system/lib/features/planning/data/planning_repository.dart#L25) · [Check](ledger_review_test.dart#L371)

### 14. Delayed SMS messages move spending between months

A transaction dated 30 November in the message, delivered at 00:01 on 1 December, appeared in December. The importer always uses the receipt time. Parse unambiguous transaction dates, retaining the receipt timestamp separately.

[Date assignment](../money_management_system/lib/features/sms_intelligence/data/services/sms_import_service.dart#L153) · [Check](ledger_review_test.dart#L231)

### 15. CSV import silently changes impossible dates

Import `2026-02-31`. The stored date is 3 March 2026. The year check accepts the normalized result from `DateTime.tryParse`. Validate the original calendar components and report the offending row.

[Date validation](../money_management_system/lib/features/data_management/data/transaction_files.dart#L97) · [Check](ledger_review_test.dart#L359)

### 16. Undoing a transfer loses the SMS review flag

Match a ₹299 SMS debit awaiting review with a ₹299 cash credit, then unmatch them. The debit now counts as an ordinary expense and has left the queue. Matching clears the review flag. Undo restores only direction and transfer links. Preserve the prior review state or require explicit review before matching.

[Link](../money_management_system/lib/features/transactions/data/transfer_service.dart#L81) · [Undo](../money_management_system/lib/features/transactions/data/transfer_service.dart#L100) · [Check](ledger_review_test.dart#L266)

### 17. Recurring payment dates stop advancing

Track a monthly ₹299 charge after payments on 10 September, October and November. Import the fourth payment on 10 December. Plan still expects 10 December instead of 10 January. The app writes the expected date when tracking starts, then excludes tracked merchants from suggestions. Refresh the dates when a matching posted payment arrives.

[Suggestion filter](../money_management_system/lib/features/planning/data/recurring_repository.dart#L47) · [Dates saved](../money_management_system/lib/features/planning/data/recurring_repository.dart#L107) · [Check](ledger_review_test.dart#L195)

## Assistant and interface

### 18. The first suggested assistant question fails

Tap **Summarize this month**. The local assistant returns its generic help message and no totals. The supported query pattern contains “summary” but omits “summarize”. Test every built-in prompt against the local assistant.

[Prompt](../money_management_system/lib/features/assistant/presentation/assistant_screen.dart#L140) · [Query filter](../money_management_system/lib/features/assistant/data/finance_assistant.dart#L90) · [Check](ledger_review_test.dart#L218)

### 19. Income comparisons report expenses

With income of ₹100 this month and ₹120 last month and no expenses, ask **Compare income with last month**. The assistant reports ₹0 spending in both months. The comparison branch uses expense totals before the income branch can run. Select the requested measure first and compare that measure across both periods.

[Comparison](../money_management_system/lib/features/assistant/data/finance_assistant.dart#L133) · [Check](ledger_review_test.dart#L317)

### 20. The dashboard cash flow bar has zero height

On a 412 × 915 test display with one posted expense, Flutter laid out the colored segment at 372 × 0 logical pixels inside the 12-pixel strip. The row gives the child no minimum height. Stretch its children on the vertical axis or size each segment explicitly.

[Row layout](../money_management_system/lib/features/dashboard/presentation/screens/dashboard_screen.dart#L183) · [Widget check](ui_review_test.dart#L47)

### 21. A CSV transaction ID can open the wrong screen

Import a transaction with the ID `add` and tap it on Home. The app opens **Add transaction**. The literal route matches before the transaction detail route. Use a separate path such as `/transactions/view/:transactionId` or map external IDs to internal IDs.

[CSV ID](../money_management_system/lib/features/data_management/data/transaction_files.dart#L142) · [Routes](../money_management_system/lib/app/router.dart#L48) · [Widget check](ui_review_test.dart#L60)

## Verification

The review files are outside the app repository. Run these commands from `money_management_system` with the project's dependencies installed.

```sh
flutter analyze --no-pub
flutter test --no-pub --reporter expanded
flutter test --no-pub --reporter expanded ../review/ledger_review_test.dart ../review/edit_review_test.dart ../review/ui_review_test.dart
```

- Static analysis reported 27 informational deprecation notices about Flutter Material imports and exited with status 1. It reported no errors or warnings.
- All 22 existing tests passed. All 25 targeted checks failed on the reviewed code. These checks are selected reproductions, so the counts do not estimate the overall failure rate.
- The review covered Dart application logic, Flutter widgets and the Android SMS source. It did not exercise a physical Android device, real SMS delivery, biometric authentication, Android file pickers or live cloud requests.

