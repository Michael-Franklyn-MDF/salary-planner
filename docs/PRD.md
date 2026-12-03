# Obol v3: Product requirements

Status: living document. v1 (`v1.0`) and v2 (`v2.0`, v2.1 on `main`) were
React/JS PWAs called Salary Planner; v3 rebuilds the app in Flutter around a
pay-cycle model. v2.1 documents are in `docs/archive/`.

## 1. Overview

Obol answers one question: **how much can I safely spend today?**

- Single user (the owner), in Nairobi. Currency KES, shown as `KSh`.
- Android, iOS and web (GitHub Pages at `/salary-planner/`, installable,
  works offline).
- No backend, accounts, analytics or network calls. Data stays on the
  device.

## 2. Goals

1. "Safe to spend today" is the first thing on Home, always current.
2. Bills due before payday are set aside before anything else.
3. Logging a purchase takes under 10 seconds, with a keypad that can add
   up (`500 + 2 × 350`).
4. Bills, debts and spending are visible on a calendar.
5. Data from the old app moves over by backup file, untouched.
6. Usable at large text sizes, in light and dark, one-handed on a phone.

## 3. Non-goals

- Bank or M-PESA integration, syncing, sharing, multiple users.
- Financial advice or investment features.
- Monthly budgeting by category (spending is recorded by category for
  reference only).

## 4. The model

A **pay cycle** runs from today to the next payday.

- Setup asks for: next payday, how often you're paid (monthly, twice
  monthly, every two weeks, weekly), usual take-home pay, the money you have
  now, and whether bills should be set aside.
- **Bills** are recurring expenses, debt repayments and one-off costs due
  before payday, plus unpaid ones carried from the last cycle.
- **Free until payday** = balance − bills set aside.
- **Daily allowance** = (free + today's spending) ÷ days left.
  **Safe to spend today** = allowance − today's spending. Unspent money
  raises tomorrow's figure; overspending lowers it.
- Spending, income received and bills paid change the balance as they are
  recorded. Marking a bill paid releases its reservation.
- **Payday**: Home shows what is left and asks you to confirm the income
  received; the next cycle starts with that money plus what was left, and
  unpaid bills carry over.
- The cycle can be edited (payday, frequency, pay, balance, reserving)
  without restarting it.

Exact formulas are in `ARCHITECTURE.md` and match the old app (parity
tests).

## 5. Screens

- **Welcome**: what Obol does, Get started, Restore a backup.
- **Setup** (4 steps, Back works): payday, frequency and pay; money now and
  reserving; bills before payday (add or reuse plan items, with a preview);
  the first number.
- **Home**: date and greeting; the "Safe to spend today" card (allowance,
  progress, days to payday, tap for the breakdown); free until payday;
  record income; Coming up (bills, tap to mark paid or edit); Today's
  spending. On payday it shows a "Left from this cycle" card instead.
- **Add expense / record income**: amount with sums, category chips (with
  Manage), date (today by default, no future dates), note. Fits a 360×640
  screen. An unsaved draft survives leaving the screen; discarding an edit
  asks first. Physical keyboards work.
- **Activity**: spending and income by day with day totals; tap to edit.
- **Calendar**: month grid (Monday first) with bill and spending markers,
  today and payday marked; the selected day lists what is due (mark paid)
  and what was spent.
- **Plan**: Recurring, One-off and Debts with counts and totals; items
  without a day are flagged; edit or delete in a sheet.
- **Settings**: your name, pay cycle, categories (deleting one moves its
  entries to Other), appearance (system, light, dark), your data (export,
  import, clear all), help, privacy, terms.
- Saving, deleting and paying show a snackbar with **Undo**. Destructive
  actions that can't be undone ask first.
- If stored data can't be read, a recovery screen offers to export it and
  never overwrites it.

## 6. Design

Obol navy on cool grey, white surfaces; Lora for money, Inter for
everything else. One accent; red only for overspending, overdue bills and
destructive actions. Every text colour meets WCAG AA in both themes. Phones
get a floating dock with a separate Add button; tablets and desktops get a
navigation rail and two-column layouts.

## 7. Data

- Stored as one JSON document (schema v4) under `salary-planner-v1`; the
  pay cycle is under `obol`. Backups use the same format and import into
  either app.
- Schemas v1–v4 are migrated on load or import; newer schemas are refused
  with a message rather than guessed at.
- A raw copy is kept before the first migration. Loading failures never
  write anything.

## 8. Open items

1. **Privacy policy and terms** are marked DRAFT in the app. The owner must
   approve final text before any app store release.
2. **App store release** (Play Console, TestFlight) needs the owner's
   accounts and signing keys.
3. **Moving web data automatically** instead of by backup file would need
   reading the old `localStorage` key directly (one extra small package,
   `package:web`). Currently not done, by decision.

## 9. Success criteria

- A purchase is logged in under 10 seconds.
- A backup exported from the old app imports with every item present and
  the same "safe to spend" figure.
- The web app installs, works offline, and an installed old copy updates
  to it without a blank screen.
- All screens work at 200% text on a 360×640 phone, in light and dark.
