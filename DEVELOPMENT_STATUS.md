# Development Status

## Scope rule
Build phase by phase. Finish, verify, and report each phase before starting the next.

## Current phase: Phases 3–7 — COMPLETE

### Phase 3 — Dashboard & History (verified from source, retained)
- [x] Monthly income/expense totals, net cash flow, balance overview (uses `transaction_date`)
- [x] Recent transactions, category-wise spending, month/year selector
- [x] Full history with search (title/notes/person), category/type filters, custom date range, daily grouping
- [x] Calendar with per-day indicators and quick add on a selected date

### Phase 4 — Budgets & Recurring (NEW)
- [x] `budgets` model/repository/providers; screen with overall + per-category budgets, month selector, progress bars, overspend indicators, add/edit/delete dialogs (amount `0` = delete)
- [x] `recurring_rules` model/repository/providers; list + form screens
- [x] Daily/weekly/monthly/yearly schedules; expense & income; start/optional end date
- [x] Pause/resume/skip-next; generation runs at app startup, on form save and pull-to-refresh
- [x] Missed occurrences caught up on every run (cap 400/run, remainder next run)
- [x] No duplicates: partial unique index `uq_transactions_recurring_occurrence` + `ConflictAlgorithm.ignore`
- [x] Monthly/yearly re-clamp against the rule's original `anchorDay` (31st → Feb 28 → Mar 31, no drift)
- [x] Deleting a rule stops future generation; generated history is kept (`ON DELETE SET NULL`)

### Phase 5 — Analytics (NEW)
- [x] fl_chart PieChart (category share, top 5 + Others) and BarCharts (daily spend, 6-month income vs expense)
- [x] Presets: this month / 3 / 6 months / this year / all time + custom date range picker
- [x] Avg daily expenditure, highest spending category, biggest day, month comparisons — real SQL over `transaction_date`

### Phase 6 — Export & Backup (NEW)
- [x] CSV export: all / selected month / date range; RFC4180 escaping for commas, quotes, multiline notes; UTF-8 BOM; shares via Android share sheet
- [x] JSON backup: version + app marker + all tables (transactions, categories, budgets, recurring rules, settings incl. opening balance)
- [x] Validation with user-facing errors (bad JSON, foreign file, newer version, invalid amounts/dates, missing categories)
- [x] Restore: validation before any write, confirm dialog with row counts, single SQLite transaction (children-first wipe → re-insert), no partial restore, repeatable

### Phase 7 — Polish & Release
- [x] Navigation: Settings → Tools tiles for Recurring, Export & backup, Calendar; router routes `/recurring`, `/recurring/new`, `/recurring/:id`, `/export`
- [x] Startup recurring generation wired in `app.dart`; writes bump `financialDataRevisionProvider` so dashboard/history/analytics refresh
- [x] `flutter analyze` — **No issues found**
- [x] `flutter test` — **88 tests passed** (adds budget repo, recurring generation/dedup/month-length/skip/pause/end-date, CSV escaping, backup validate/restore)
- [x] `flutter build apk --release` — see Verification below

### Verification (Phase 7 final run)
- `flutter clean` → `flutter pub get` → `flutter analyze` (clean) → `flutter test` (88/88)
- `flutter build apk --release` → `build/app/outputs/flutter-apk/app-release.apk`

### Notes / decisions
- Money remains integer paise; no floating-point storage.
- `transaction_date` drives every historical calculation; `created_at` is creation metadata only.
- No schema migration needed: `kDatabaseVersion = 1` already contained `recurring_rules`, `budgets` and the unique indexes.
- Release build signed with debug keys (unchanged) — fine for direct sideload install.
- Release manifest has **no** INTERNET permission (debug/profile only, Flutter default).
- No cloud/Firebase/network features.

## Known limitations
- Backup restore replaces all local data (by design, with confirmation dialog).
- Recurring generation runs while the app is open (startup / screen refresh), not from a background service.
