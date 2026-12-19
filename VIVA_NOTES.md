# SpendSmart — VIVA Notes

Quick reference for the project viva. Everything here reflects the actual code in this repository.

---

## 1. Project Overview

- **What:** A premium student expense-tracking Flutter app (Mobile Application Development university project).
- **Scope:** Functional Flutter app with Provider-managed state, local demo mode, and optional Supabase authentication/cloud data sync.
- **Platforms:** Web (primary, deployed to GitHub Pages) and Android.
- **Live demo:** https://anjalibahukhandi3.github.io/Smartspend/ (available after GitHub Pages deployment succeeds).

---

## 2. Tech Stack

| Component | Choice | Why |
|---|---|---|
| Framework | Flutter (Material 3) | Single codebase for web + Android |
| State management | Provider | Official recommended approach for small apps |
| Charts | fl_chart | Donut, bar and line charts |
| Cloud data/auth | supabase_flutter | Account auth, Postgres, storage, and realtime sync |
| Local cache/settings | shared_preferences | Preferences, per-account cached rows, and queued writes |
| Fonts | Bundled Plus Jakarta Sans | Consistent typography without runtime font downloads |
| Formatting | intl | Currency and date formatting |
| Device integrations | ML Kit, camera, speech_to_text, local_auth | Receipt OCR, camera, voice entry, and supported device biometrics |

---

## 3. Architecture (`lib/`)

- `main.dart` — entry point; wires all providers with `MultiProvider`.
- `app.dart` — `MaterialApp` root; light + dark `ThemeData`, theme mode from provider.
- `core/` — shared building blocks:
  - `constants/` — app-wide constants and strings.
  - `theme/` — colors, gradients, text styles, ThemeData.
  - `utils/` — formatters, validators.
  - `widgets/` — reusable components (buttons, glass card, floating nav bar, stat card…).
  - `motion/` — animation system (entrances, haptics, app logo).
- `models/` — plain data classes: Expense, Category, Budget, Goal, AppNotification, UserProfile, IncomeEntry, LedgerEntry.
- `data/sample_data.dart` — category definitions and shared app data configuration.
- `data/repositories/` and `core/services/` — Supabase access, per-user offline cache, and queued retry operations.
- `providers/` — `ChangeNotifier` state: expense, budget, goal, theme, currency, notification, notification prefs, user, income, lend/borrow.
- `screens/` — one folder per feature: splash, onboarding, auth, dashboard, expenses, budgets, analytics, goals, income, lend_borrow, split_bill, advice, notifications, profile, settings.

---

## 4. Data Flow (frequent viva question)

```
Screens → Providers (ChangeNotifier) → Repositories → Supabase / per-user cache
```

Every add/edit/delete updates provider state and calls `notifyListeners()`, so dashboard, transactions, analytics and budget progress update together. Repositories persist account data to Supabase when configured and keep account-scoped cached rows for offline use.

---

## 5. Key Concepts to Be Ready to Explain

- **Provider vs setState** — avoids prop-drilling; only widgets listening to a provider rebuild.
- **ChangeNotifier / notifyListeners** — the observable pattern behind Provider.
- **IndexedStack** — keeps all tabs alive in the floating bottom-nav shell (state preserved).
- **ThemeMode (light/dark/system)** — persisted with shared_preferences, restored on restart.
- **First-launch flag** — onboarding runs once; the flag is stored in SharedPreferences.
- **Currency switching** — display-only formatting via intl; amounts stay in base currency.

---

## 6. Likely Viva Questions

**Q: Is this connected to a real database?**
A: Supabase is integrated for authentication and account-scoped data when configured. Repositories use local account-scoped cache and queue failed cloud writes. Without backend credentials, cloud features are unavailable and the app uses local demo mode.

**Q: How does the login work?**
A: `AuthProvider` uses Supabase Auth for email/password, email OTP, recovery, and Google OAuth when configured. It also has a local demo mode when Supabase is unavailable.

**Q: How do charts update when I add an expense?**
A: The expense provider notifies listeners; dashboard line chart, analytics donut/bar and budget bars all rebuild from provider data.

**Q: What is a Provider?**
A: A wrapper around InheritedWidget that exposes ChangeNotifier state down the widget tree and rebuilds only listening widgets.

**Q: How is the theme persisted?**
A: `ThemeProvider` writes the chosen ThemeMode to SharedPreferences on change and restores it at startup.

**Q: What are the app's limitations?** (good to admit honestly)
A: Email OTP and Google OAuth need external provider configuration; Apple sign-in is a placeholder; in-app reminders are not OS push notifications; the Android release build needs a private release keystore before Play Store submission; currency switching only changes display formatting.

**Q: How does the Income Manager work?**
A: Two tabs — Job Income stores a fixed monthly salary plus occupation and can auto-calibrate the monthly budget from it (IncomeProvider); Other Earnings lists ad-hoc income entries.

**Q: How is Lend & Borrow implemented?**
A: A LedgerEntry model (person, amount, direction gave/took, date, settled flag) stored via LendBorrowProvider with SharedPreferences persistence — outstanding vs settled tabs, settle and delete actions.

**Q: What happens if I leave the Add Expense screen with unsaved data?**
A: A PopScope blocks the pop when the form is dirty and shows a confirm-discard dialog; saving clears the dirty flag so navigation goes through normally.

**Q: How does the app look on a desktop browser?**
A: MaterialApp.builder clamps the app to a centered phone-width column with side borders on wide screens; phones use the natural full-width layout.

---

## 7. Screen Count

**35+ screens** across: splash, onboarding (3 pages), auth (3), dashboard, expenses (6), budgets (2), analytics, goals (4), income, lend & borrow, split bill, advice, notifications, profile (2), settings (4).
