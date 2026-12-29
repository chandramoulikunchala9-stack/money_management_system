# Money Matters design system

## Direction

Money Matters is a precise, calm financial instrument for everyday use. It
uses familiar Android structure, generous whitespace, dense-enough financial
rows, and an emerald shell that makes the product recognizable without
turning data into decoration. The signature move is a continuous cash-flow
“river”: income, spending, and safe-to-spend amounts share one visual grammar
across the dashboard, analytics, budgets, and assistant summaries.

## Color roles

- Brand / primary: `#064E3B`
- Primary container: `#D7F4E7`
- Income / positive: `#00765B`
- Expense / destructive: `#BA3E40`
- Warning: `#D97706`
- Light background: `#F8FAFC`
- Light surface: `#FFFFFF`
- Dark background: `#0F172A`
- Dark surface: `#172033`
- Outline: `#DDE7E4`

Colors are consumed through Material color roles. Raw values belong only in
theme construction and chart palettes. Income and expense always pair color
with an icon, sign, or label.

## Type and numbers

Use the Material type scale with the Android system family. Financial amounts
use tabular figures, strong weight, and explicit signs where direction could
be ambiguous. Section titles are direct nouns or actions; never use eyebrow
labels. Secondary text remains readable at system large-text settings.

## Shape and depth

Use 12dp controls, 16dp sheets and grouped surfaces, and fully rounded chips.
Prefer tonal separation and full outlines over decorative shadows. Cards are
reserved for genuinely independent summaries; transaction lists, forms, and
settings use sections and dividers instead of nested cards.

## Navigation and layout

Compact phones use Home, Activity, Plan, Insights and More. Activity opens
the transaction list. Expanded widths use a scrollable navigation rail.
Home and More both lead to Import & sync. Unresolved entries stay out of
totals and show a review action. Transaction details list matching sources.
Top app bars provide context, the system Back gesture always works, and a
single FAB appears only where a screen has one dominant creation action.

## Motion

Use Material fade-through between primary destinations and shared-axis motion
inside a feature. Keep durations between 180–300ms and honor reduced-motion
settings. The cash-flow river may animate once when the range changes; tables
and financial values never bounce or count theatrically.

## States and copy

Every data surface defines loading, empty, error, and populated states. Empty
states explain the next useful action. Errors state what failed and how to
recover. Destructive actions require confirmation and show a snackbar with an
undo action when recovery is safe.
