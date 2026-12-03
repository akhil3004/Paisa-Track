# PaisaTrack

PaisaTrack is a production-quality, offline-first Android expense/income manager built with Flutter and SQLite. Phase 2 adds full transaction entry and editing on top of the Phase 1 foundation.

## Features (Phase 2)
- **Offline SQLite**: `sqflite` with FK enforcement, migrations, seeded defaults, and duplicate protection.
- **Money in paise**: All amounts are stored as integer paise. INR formatting uses Indian grouping.
- **Date-only storage**: `transaction_date` is `YYYY-MM-DD` (local) and kept separate from `created_at`/`updated_at`.
- **Dark premium theme**: Inter font, M3 tokens, card/dialog/nav styles.
- **Navigation**: Stateful shell with Home, Transactions, Insights, Budgets, Settings.
- **Transaction entry**: FAB opens a validated income/expense form with amount, title, category, date, payment method, person, and notes.
- **Create/edit/delete**: Tap a recent or history transaction to edit; delete requires confirmation.
- **Live refresh**: Dashboard, history, and settings reload after every successful write.
- **Dashboard**: Monthly totals, category breakdown (expenses only), recent transactions, current balance (opening balance + all-time), overall budget tracking, daily average.
- **History**: Month view grouped by day (descending), with editable entries.
- **Analytics/Budgets/Settings**: Real DB reads (no placeholder actions).

## Tech
- Flutter 3.47.9 / Dart 3.13.7
- `flutter_riverpod 3.4.3`, `go_router 18.1.2`, `sqflite 2.4.5`, `intl 0.20.3`, `path 1.9.1`, `uuid 4.6.0`
- `sqflite_common_ffi 2.4.5` (dev)

## Project layout
- `lib/core/theme/` – palette and theme
- `lib/core/database/` – schema, migrations, seed, `AppDatabase`
- `lib/core/utils/` – date helpers, currency formatting, category visuals
- `lib/core/router/` – app router (stateful shell)
- `lib/shared/` – models/providers/widgets
- `lib/features/` – dashboard, history, transactions, analytics, budgets, settings
- `test/` – helpers, unit tests, repository tests, widget/smoke tests

## Defaults
- **Categories**: 24 (16 expense, 8 income), deterministic IDs, icons/colors
- **Settings**: `currency_code = INR`, `opening_balance_paise = 0`

## Setup (local)
1. Use Flutter from `C:\Users\akhil\flutter` (add to PATH). Set Android SDK env vars:
   ```powershell
   $env:Path = "C:\Users\akhil\flutter\bin;" + $env:Path
   $env:ANDROID_HOME = "$env:LOCALAPPDATA\Android\Sdk"
   $env:ANDROID_SDK_ROOT = $env:ANDROID_HOME
   ```
2. From repo root `C:\Users\akhil\paisa_track`:
   ```powershell
   flutter pub get
   flutter analyze
   flutter test
   flutter build apk --debug
   ```
3. App package/id: `com.akhil.paisa_track`, label: `PaisaTrack`.

## Notes
- All money stored as integer paise. No floating point for amounts.
- `transaction_date` uses local date-only keys; never UTC-shifted.
- Recurring transactions cannot create duplicates for the same rule+date.
- Only one overall budget and one category budget per (category, month).
- The add-transaction FAB is available from the app shell in Phase 2.
