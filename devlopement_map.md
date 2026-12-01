# **Money Matters — Complete development plan**

**Money Matters** will be an Android-first, offline-first, AI-powered personal finance management application built with Flutter.

Unlike traditional finance applications, Money Matters will not require a backend, cloud database, mandatory registration or bank account credentials. It will automatically understand bank transaction SMS messages and convert them into meaningful financial reports.

# **Money Matters**

Understand your money. Control your future.

Personal Finance & AI Assistant

Platform

**Android**

Framework

**Flutter**

Backend

**None**

Database

**Local SQLite**

AI architecture

**Hybrid AI**

Currency default

**INR (₹)**

Authentication

**Local PIN / Biometrics**

Internet

**Optional**

# **1. Product requirements**

The application will have the following major modules.

| Module           | Functionality                                 |
| ---------------- | --------------------------------------------- |
| Dashboard        | Financial overview and summaries              |
| Transactions     | Manage debits and credits                     |
| SMS Intelligence | Automatically detect bank transactions        |
| Bank Accounts    | Track multiple accounts                       |
| Categories       | Organize income and expenses                  |
| Analytics        | Weekly, monthly, yearly and custom reports    |
| Budgets          | Set spending limits                           |
| AI Assistant     | Ask questions about personal finances         |
| Subscriptions    | Detect recurring payments                     |
| Savings Goals    | Track financial goals                         |
| Reports          | Export financial data                         |
| Security         | PIN, biometrics and encryption                |
| Settings         | AI configuration, permissions and preferences |
| Backup & Restore | User-controlled local backup                  |

# **2. Complete technical architecture**

Optional internet connection with user consent

**External AI provider**

Gemini / OpenAI — user-configured

We will follow a **feature-first Clean Architecture** approach. This means the UI, business logic, database and native Android integrations remain separate.

If we change the AI provider or database in the future, we won't need to rewrite the entire application.

# **3. Technology stack**

Since you already have experience with Flutter and Riverpod through your Pick & Go application, we can continue using a similar state management approach here.

| Component                    | Technology                      |
| ---------------------------- | ------------------------------- |
| Frontend                     | Flutter + Dart                  |
| Design system                | Material 3                      |
| State management             | flutter_riverpod                |
| Routing                      | go_router                       |
| Database                     | drift + SQLite                  |
| Native integration           | Kotlin + MethodChannel          |
| Live SMS detection           | Android BroadcastReceiver       |
| Background tasks             | WorkManager                     |
| Charts                       | fl_chart                        |
| Date and currency formatting | intl                            |
| Secure storage               | flutter_secure_storage          |
| Authentication               | local_auth                      |
| Permissions                  | permission_handler              |
| Local AI                     | LiteRT-compatible models        |
| Cloud AI                     | REST API integration            |
| File import/export           | file_picker + share_plus        |
| PDF reports                  | pdf + printing                  |
| Testing                      | flutter_test + integration_test |
| Version control              | Git + GitHub                    |

We will use native Kotlin for critical SMS functionality rather than making the entire application dependent on an SMS-reading Flutter package.

# **4. UI/UX design direction**

I recommend a premium, minimal fintech interface with emerald green, neutral backgrounds, clean typography and both light and dark themes.

[FinFlow: Cross-Platform Finance Tracker | Omar Afifi](https://images.openai.com/static-rsc-4/7iK7sIQSOi0wyYtf7pmdvbGGM9K03BusadqgxNbFiqPboz0kCcPF345E3dcTUXy1s8p6q6nxDfGB1RZvD46gu4lnApvOcwWOklHc-NY0LhUPKJnKV4QYt5n1JV9p0UlRd7TBJsUpAPpiaWtgdKajEmMLdftd0Ubu6b1Pjrwn7hc?purpose=inline)

**Home dashboard**

Financial overview and recent transactions

[Budget Nest - Personal Finance Tracker & Budgeting App](https://images.openai.com/static-rsc-4/tJZ6Y2aUSlFbPGbRDwCdKhIc_MsERR3L1ohQda06NwMqUKQRWrSn17HDYBLAX1TMSvzd_aroG1CHgZCSKoaPK06ahIfvX0_9MsjB8jpSck-LkaZBf_hWwpV3cjgzo6y-jip9jhLcS_5GZOxvR7CVbW4958Eu3MhXtEpfkFbjYaY?purpose=inline)

**Transactions**

Search, filters and transaction details

[Hanimani - Know Where Your Money Goes](https://images.openai.com/static-rsc-4/JyC2vHazw6f1frNJuxMt96Lv4Wgzfii70PC-_EpPtqKbZZrb94NgFYVrP84_GCng3Y_RJ5RnecKOFs1abTFkjNJBXrCA_WQWaTu222BXHl7hHW3EuI2BOlggsM1pcjOHB6abancl4ILHl1E6rarwmQR7y9nObpsWQ0KOxxeeCdU?purpose=inline)

**Analytics**

Spending patterns and comparisons

[Features](https://images.openai.com/static-rsc-4/M23zHoIUGmoGXIUTlgimb8LVazq4SlWDgAkqu_8JhSUaTiFsw3BGB2gMZU85lnqTPfzUdl_lP_BSI60SZLFmRaksT36it6P7fFDfuWUtdzGnk5PUdFVUzXWhNWAQs8gUA6NAQgw8XYjdNaaHSIKBWBDZhBLglSjsk2ghUbkioBE?purpose=inline)

**AI Assistant**

Natural-language financial questions

These are visual references, not implemented Money Matters screens.

### **Design system**

Primary

\#064E3B

Income

\#10B981

Expense

\#EF4444

Background

\#F8FAFC

Dark

\#0F172A

### **Proposed dashboard preview**

9:41

Personal finance

# **Money Matters**

WeekMonthYear

Net cash flow

# **₹16,550**

Income

## **₹35,000**

Expenses

## **₹18,450**

**Spending breakdown**

Food & dining

₹6,458

Shopping

₹4,613

Travel

₹3,690

Other

₹3,690

### **Recent transactions**

Swiggy

Food & dining

-₹450

Salary

Income

+₹35,000

Amazon

Shopping

-₹1,299

Uber

Transport

-₹240

HomeActivityInsightsAI

Interactive UI concept — sample financial data only.

# **5. SMS intelligence architecture**

This will be the core differentiating feature of Money Matters.

1. **Read SMS inbox**

   Access historical messages using native Android APIs after obtaining permission.
2. **Message filtering**

   Identify financial transaction messages and discard unrelated messages, advertisements and OTPs.
3. **Bank identification**

   Identify HDFC, SBI, ICICI, Axis, Kotak and other supported banks.
4. **Transaction parsing**

   Extract amount, transaction date, direction, merchant, account identifier and reference number.
5. **Transaction validation**

   Identify failed, pending, reversed and successful transactions.
6. **Duplicate detection**

   Prevent multiple SMS alerts for the same transaction from inflating expenses.
7. **Categorization**

   Apply merchant rules, user preferences and optional local AI classification.
8. **Local storage**

   Save the validated transaction to SQLite.
9. **Dashboard refresh**

   Riverpod and Drift reactive streams update the UI.

### **Supported transaction types**

| Transaction              | Handling                             |
| ------------------------ | ------------------------------------ |
| UPI payment              | Debit or credit                      |
| Debit card payment       | Expense                              |
| Credit card purchase     | Expense and liability                |
| Salary                   | Income                               |
| ATM withdrawal           | Transfer to cash wallet              |
| Bank transfer            | Income, expense or internal transfer |
| Refund                   | Adjustment to original expense       |
| EMI payment              | Loan repayment                       |
| Interest                 | Income                               |
| Failed payment           | Excluded from totals                 |
| OTP message              | Ignored                              |
| Credit card bill payment | Liability settlement                 |

This distinction is extremely important. If you spend ₹5,000 using a credit card and later pay the ₹5,000 credit card bill, the app must not report ₹10,000 as expenses.

# **6. Hybrid AI architecture**

We will build three levels of intelligence.

**Level 1 — Rule-based intelligence**

Offline · No API cost

Merchant identification, transaction parsing, recurring payments, financial calculations and spending alerts.

**Level 2 — On-device AI**

Offline · No API cost

Unknown merchant classification, transaction category prediction and learning from user corrections.

**Level 3 — Cloud AI**

Optional internet · Provider usage costs may apply

Advanced financial questions, personalized summaries and explanations of spending patterns.

### **How AI answers financial questions**

Suppose you ask:

*"How much did I spend on food last month compared to this month?"*

The workflow will be:

The AI will not have unrestricted access to the database. It will request approved functions such as:

```
getTotalExpenses(startDate, endDate)
getTotalIncome(startDate, endDate)
getCategoryExpenses(category, dateRange)
compareMonthlySpending(month1, month2)
getTopMerchants(dateRange)
getRecurringPayments()
getBudgetStatus()
```

The application performs the actual calculations locally, and the AI explains the results.

For cloud AI, we will use a user-provided API key stored in secure storage. We will not embed a developer API key in the APK. Cloud AI will be disabled by default.

# **7. Local database architecture**

We will design the database to support future features without requiring a complete rewrite.

Core database relationships — simplified ER diagram.

### **Complete database tables**

| Table                  | Responsibility                                |
| ---------------------- | --------------------------------------------- |
| accounts               | Bank, cash, wallet and credit card accounts   |
| transactions           | Financial transaction ledger                  |
| categories             | Income and expense categories                 |
| merchants              | Normalized merchant names                     |
| merchant_rules         | User-defined categorization rules             |
| sms_records            | Processed SMS fingerprints and parsing status |
| budgets                | Category and monthly limits                   |
| recurring_transactions | Subscriptions and recurring payments          |
| savings_goals          | Financial goals                               |
| tags                   | Custom transaction labels                     |
| transaction_tags       | Transaction-to-tag mapping                    |
| ai_settings            | AI provider configuration, excluding secrets  |
| app_settings           | Application preferences                       |
| sync_state             | Local SMS scanning checkpoints                |

### **Important database decisions**

We will store money as **integer paise**, not floating-point numbers.

```
// ₹1,250.50
final int amountInPaise = 125050;
```

This avoids floating-point rounding errors in financial calculations.

Other database rules include unique transaction IDs, indexed transaction dates, database migrations, transactional writes and duplicate detection.

# **8. Complete project folder structure**

```
money_matters/
│
├── android/
│   └── app/src/main/kotlin/
│       └── .../
│           ├── MainActivity.kt
│           ├── SmsReader.kt
│           ├── SmsReceiver.kt
│           └── SmsChannel.kt
│
├── assets/
│   ├── icons/
│   ├── fonts/
│   ├── bank_patterns/
│   └── ai_models/
│
├── lib/
│   ├── main.dart
│   │
│   ├── app/
│   │   ├── app.dart
│   │   ├── router.dart
│   │   └── bootstrap.dart
│   │
│   ├── core/
│   │   ├── constants/
│   │   ├── database/
│   │   │   ├── app_database.dart
│   │   │   ├── tables/
│   │   │   ├── daos/
│   │   │   └── migrations/
│   │   ├── theme/
│   │   ├── security/
│   │   ├── errors/
│   │   ├── services/
│   │   └── utils/
│   │
│   ├── features/
│   │   ├── onboarding/
│   │   ├── dashboard/
│   │   ├── transactions/
│   │   ├── accounts/
│   │   ├── categories/
│   │   ├── sms_intelligence/
│   │   ├── analytics/
│   │   ├── budgets/
│   │   ├── subscriptions/
│   │   ├── savings_goals/
│   │   ├── ai_assistant/
│   │   ├── reports/
│   │   ├── backup/
│   │   └── settings/
│   │
│   └── shared/
│       ├── widgets/
│       ├── models/
│       └── providers/
│
├── test/
├── integration_test/
├── docs/
│   ├── ARCHITECTURE.md
│   ├── PROJECT_STATUS.md
│   ├── DATABASE_SCHEMA.md
│   ├── SMS_PARSING.md
│   └── PRIVACY.md
│
├── pubspec.yaml
└── README.md
```

Each major feature will follow this internal structure where appropriate:

```
transactions/
├── data/
│   ├── datasources/
│   ├── models/
│   └── repositories/
├── domain/
│   ├── entities/
│   ├── repositories/
│   └── usecases/
└── presentation/
    ├── screens/
    ├── providers/
    └── widgets/
```

# **9. Development roadmap**

Overall development progress

# **0%**

0 / 39 tasks

### **Phase 1 — Foundation & Core Finance**

Week 1–2

Current phase

Flutter project initialization

Clean Architecture setup

Theme and navigation

SQLite database integration

Transaction CRUD

Bank account management

Dashboard and date filters

Basic financial analytics

### **Phase 2 — SMS Intelligence**

Week 3–4

Native Android SMS integration

Historical SMS scanning

Bank-specific parsing rules

Duplicate detection

Automatic transaction categorization

Live SMS processing

Transaction review workflow

### **Phase 3 — Advanced Finance Management**

Week 5

Monthly budgets

Recurring payments

Credit card tracking

Internal transfer reconciliation

Savings goals

Advanced analytics

### **Phase 4 — Hybrid AI Integration**

Week 6–7

AI provider abstraction

On-device classification

Cloud AI configuration

Financial assistant chat

Approved analytics tools

AI-generated financial insights

### **Phase 5 — Security & Data Management**

Week 8

Database encryption

Biometric authentication

Local backup and restore

CSV import and export

PDF financial reports

Privacy controls

### **Phase 6 — Testing & Production Release**

Week 9

Unit and integration testing

Real bank SMS format testing

Performance optimization

Google Play permission declaration

Privacy policy

Signed release APK / AAB

&#x20;Copy development roadmap

The nine-week schedule is an estimate, not a fixed deadline. SMS parsing accuracy, AI device compatibility and Play Store approval could require additional time.

# **10. Infrastructure and running costs**

| Service                           | Expected cost             |
| --------------------------------- | ------------------------- |
| Flutter SDK                       | Free                      |
| SQLite                            | Free                      |
| Backend hosting                   | ₹0                        |
| Cloud database                    | ₹0                        |
| SMS reading                       | ₹0 in API fees            |
| Local analytics                   | ₹0                        |
| On-device AI                      | ₹0 in API fees            |
| Cloud AI                          | Optional, usage-based     |
| GitHub repository                 | Free tier available       |
| APK installation for personal use | Free                      |
| Play Store developer registration | Separate registration fee |

The core application will work without paid infrastructure.

# **Phase 1 — Start development**

We will now begin building the actual application, step by step.

## **Step 1.1 — Verify your development environment**

Open PowerShell or the terminal in VS Code.

Run:

```
flutter --version
```

Then:

```
flutter doctor -v
```

Check whether your Android mobile is detected:

```
flutter devices
```

You can use your physical Android phone for testing instead of running a resource-heavy Android emulator.

Enable Developer Options and USB debugging on the phone if required.

## **Step 1.2 — Create the Flutter project**

Navigate to your Desktop.

```
cd $HOME\Desktop
```

Create the application:

```
flutter create --org com.moneymatters --platforms=android --android-language=kotlin money_matters
```

Open the project:

```
cd money_matters
code .
```

Your project details will be:

| Property                | Value                          |
| ----------------------- | ------------------------------ |
| Project name            | money_matters                  |
| Display name            | Money Matters                  |
| Proposed application ID | com.moneymatters.money_matters |
| Platform                | Android                        |
| Native language         | Kotlin                         |

We can change the application ID before publishing if you want a different permanent identifier.

## **Step 1.3 — Install the initial dependencies**

We will install only the packages required for Phase 1. SMS and AI dependencies will be added later.

Run:

```
flutter pub add flutter_riverpod go_router
```

Database dependencies:

```
flutter pub add drift drift_flutter
```

Code generation:

```
flutter pub add --dev drift_dev build_runner
```

UI and utility dependencies:

```
flutter pub add fl_chart intl uuid
```

Then run:

```
flutter pub get
```

This allows Flutter to resolve compatible package versions instead of hardcoding potentially outdated versions.

## **Step 1.4 — Create the initial folders**

Run this PowerShell script from the project root:

```
 $folders = @(
    "lib/app",
    "lib/core/constants",
    "lib/core/database/tables",
    "lib/core/database/daos",
    "lib/core/database/migrations",
    "lib/core/theme",
    "lib/core/security",
    "lib/core/services",
    "lib/core/utils",
    "lib/features/onboarding",
    "lib/features/dashboard",
    "lib/features/transactions",
    "lib/features/accounts",
    "lib/features/categories",
    "lib/features/analytics",
    "lib/features/settings",
    "lib/shared/widgets",
    "lib/shared/models",
    "lib/shared/providers",
    "assets/icons",
    "assets/fonts",
    "assets/bank_patterns",
    "docs",
    "integration_test"
)

foreach ($folder in $folders) {
    New-Item -ItemType Directory -Force -Path $folder | Out-Null
}

Write-Host "Money Matters project structure created."
```

## **Step 1.5 — Set the application name**

Open:

`android/app/src/main/AndroidManifest.xml`

Find the application label and change it to:

```
android:label="Money Matters"
```

Do not add SMS permissions yet. We will implement those in Phase 2 after the core finance engine is working.

## **Step 1.6 — Create the first application screen**

Replace the contents of `lib/main.dart` with the following:

```
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  runApp(
    const ProviderScope(
      child: MoneyMattersApp(),
    ),
  );
}

class MoneyMattersApp extends StatelessWidget {
  const MoneyMattersApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Money Matters',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF064E3B),
        ),
        scaffoldBackgroundColor:
            const Color(0xFFF8FAFC),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF10B981),
          brightness: Brightness.dark,
        ),
      ),
      themeMode: ThemeMode.system,
      home: const WelcomeScreen(),
    );
  }
}

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment:
                  MainAxisAlignment.center,
              children: [
                Container(
                  width: 88,
                  height: 88,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    borderRadius:
                        BorderRadius.circular(24),
                  ),
                  child: Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 44,
                    color: colors.onPrimary,
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'Money Matters',
                  style: Theme.of(context)
                      .textTheme
                      .headlineMedium
                      ?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Understand your money.\n'
                  'Control your future.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .bodyLarge,
                ),
                const SizedBox(height: 32),
                Chip(
                  avatar: const Icon(
                    Icons.lock_outline,
                    size: 18,
                  ),
                  label: const Text(
                    'Private. Secure. Offline-first.',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
```

## **Step 1.7 — Run the application**

```
flutter analyze
```

If there are no errors, run:

```
flutter run
```

Your first screen should look approximately like this:

9:41

# **Money Matters**

Understand your money.\
\
&#x20;       Control your future.

Private. Secure. Offline-first.

Expected initial application screen

## **Step 1.8 — Initialize Git**

```
git init
git add .
git commit -m "Initial Money Matters Flutter setup"
git branch -M main
```

We will also maintain a `PROJECT_STATUS.md` file throughout development so that any AI coding agent can understand what has been implemented, what is pending and what needs to be done next.

# **Next development steps**

After the initial application runs successfully, we will proceed in this order:

| Step    | Implementation                            |
| ------- | ----------------------------------------- |
| 1.1–1.8 | Project initialization                    |
| 1.9     | Project documentation                     |
| 1.10    | Global theme and reusable components      |
| 1.11    | GoRouter and bottom navigation            |
| 1.12    | SQLite database schema                    |
| 1.13    | Transaction repository                    |
| 1.14    | Add, edit and delete transactions         |
| 1.15    | Bank account management                   |
| 1.16    | Dashboard implementation                  |
| 1.17    | Weekly, monthly and custom-date filtering |
| 1.18    | Analytics and charts                      |
| 1.19    | Phase 1 testing                           |

**Important decisions and limitations:** I have selected Material 3, Riverpod, Drift, Kotlin integration, INR as the default currency and a green fintech design without requiring further input from you. These are proposed architectural decisions and can be changed. Google Play SMS permission approval, encrypted database integration and on-device AI compatibility still need verification. No project files have been created on your computer, and the starter code has not been compiled or tested on your device yet.

**For now, complete Steps 1.1 through 1.8.** Once the application launches, share your terminal output or a screenshot. We will then implement the production-ready theme, navigation and local database.