# Money Matters privacy policy

This draft describes current app behavior. The publisher must add a working
support contact and publish it at a public URL before listing the app.

## Ledger and device security

The app stores accounts, entries, categories, and plans in an encrypted
database on your device. The database key and any provider API keys use
Android secure storage. You can require device authentication to open the
ledger. The app does not use advertising or analytics services.

## SMS

If you grant SMS permission, Money Matters reads bank alerts to populate your
ledger. It parses messages on the device and discards unrelated alerts and
OTPs. The app keeps extracted transaction details and processing metadata.
Message bodies are not saved in the ledger or sent to cloud providers.
You can revoke SMS access in Android settings and continue entering data
manually. Imported ledger entries stay on the device until removed.

## App notifications

Android notification access can expose all notifications. Money Matters filters
by your selected apps before inspecting an alert. It looks for payment words
and INR amounts and filters common verification codes. A private encrypted
queue holds up to 250 matching alerts until they are processed. Entries older
than seven days are discarded when the queue is read. Deselect an app to clear
its pending alerts or revoke notification access in Android settings.

## Payment reminders

With notification permission the app can post a generic reminder to choose a category. A short background job can process recent SMS and selected app notifications after an incoming alert. The reminder has no payee or amount. You can disable new payee prompts under Import & sync. Merchant preferences are stored in the encrypted ledger and included in your encrypted backup. Explicit bank and card mappings stay on this device.

## Email

You can paste an alert or connect Gmail. Gmail requires read-only mailbox
access. Your device sends payment-related searches to Google and receives
matching messages. The app extracts details locally from message text and
skips separate attachment downloads. It does not save Gmail access tokens or
raw messages in the ledger. Stop sync in Import & sync and revoke permission
in [Google Account connections](https://myaccount.google.com/connections).
Previously imported entries remain until you remove them.

## Statements

The app processes bank CSVs and text PDFs on the device. A document password
is used to open the selected PDF. The ledger stores selected transaction
details and matching information. Keep original statements and exported
reports in a location you trust.

## Optional cloud explanations

Cloud explanations are off by default. If you configure OpenAI or Google
Gemini, the app requests your approval before sending your question and
selected financial aggregates to that provider. The provider applies its own
data handling and usage terms. You can disable cloud explanations or remove
saved keys from Assistant settings.

## Exports and deletion

CSV and PDF exports are readable files. Portable backups use a passphrase you
choose and are saved where you direct. The app does not control exported
files. Clearing app storage or uninstalling removes app data on that device.
Delete copies of exported files and backups using their storage provider.
