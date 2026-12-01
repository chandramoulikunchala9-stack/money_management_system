# Product

<!-- impeccable:product-schema 1 -->

> Product facts below are taken from the user-approved `devlopement_map.md`. No
> separate product interview was required because that brief explicitly fixes
> the stack, scope, platform, privacy model, and core workflows.

## Platform

android

## Stack

Flutter and Dart, Material 3, Riverpod, GoRouter, Drift on SQLite, and native
Kotlin platform channels. The application is Android-only for the first
release and has no required backend.

## Users

Android users in India who want to understand personal cash flow without
sharing bank credentials or depending on a cloud account. They record money
manually or import it from bank transaction SMS messages, review automatic
classification, and use local reports to make spending decisions.

## Product Purpose

Money Matters turns a private, on-device transaction ledger into an accurate
view of balances, cash flow, budgets, subscriptions, and savings progress.
Success means a user can understand where money went, correct the record, and
recover or export their data without creating an account.

## Positioning

The product is offline-first and automatically understands bank SMS messages
without requiring a bank login. Optional cloud AI receives only approved,
aggregated tool results and a user-supplied API key; it never receives
unrestricted database access.

## Operating Context

- Daily transaction review and correction on an Android phone.
- Historical and live SMS scanning after explicit permission.
- Weekly, monthly, yearly, and custom-range financial review.
- Budget checks, recurring-payment review, and savings-goal updates.
- User-controlled local backup, restore, CSV export, and PDF reports.

## Capabilities and Constraints

- INR is the default currency and all money is stored as integer paise.
- Core features must work without internet access or registration.
- Failed and pending payments do not affect totals.
- Credit-card purchases and their later bill payments must not be double
  counted as expenses.
- External AI is optional, disabled by default, and configured with a secret
  stored in Android secure storage.
- SMS reading and live processing are Android-only native integrations.
- Google Play SMS permission approval and broad real-bank parser coverage must
  be verified before public distribution.

## Brand Commitments

The product name is **Money Matters** with the line “Understand your money.
Control your future.” The approved direction is premium, minimal fintech:
emerald brand color, neutral surfaces, clear income/expense semantics, Material
3 controls, and first-class light and dark themes. Copy is calm, direct, and
non-judgmental.

## Evidence on Hand

The repository contains a complete development brief in
`devlopement_map.md`. It contains sample financial data and visual references,
but no customer claims, production banking data, or externally validated SMS
corpus. Future work must not fabricate those forms of evidence.

## Product Principles

1. Private by default: keep financial data and computation on the device.
2. Accurate before clever: every number comes from deterministic local data.
3. Explain and recover: automated decisions are reviewable and data is
   exportable.
4. Optional intelligence: advanced AI augments a complete offline product.
5. Respectful finance: describe behavior without shame, hype, or gamification.

## Accessibility & Inclusion

Use Material 3 semantics, system text scaling, 48dp touch targets, meaningful
screen-reader labels, non-color status cues, and reduced-motion fallbacks.
