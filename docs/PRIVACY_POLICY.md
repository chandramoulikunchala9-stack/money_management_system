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
