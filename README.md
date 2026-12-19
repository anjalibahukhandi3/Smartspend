# SpendSmart

A Flutter expense tracker for Android, iOS, and web. Track spending, budgets, income, savings goals, and analytics. It works locally by default, with optional Supabase sign-in and cloud sync.

**Maintainer:** [Anjali](https://github.com/anjalibahukhandi3) · **Demo:** [Open the web app](https://anjalibahukhandi3.github.io/Smartspend/)

**Project origin:** Customized from [Spend-Smart by Shoaib Arshad](https://github.com/shoaibarshad80/Spend-Smart).

## Features

- **Expense tracking:** Add, edit, categorize, and review transactions.
- **Budgets and insights:** Set a monthly budget and see spending trends, category breakdowns, and a month-end outlook.
- **Income and savings goals:** Track earnings and monitor progress toward savings targets.
- **Recurring bills:** Save regular expenses, see upcoming due dates, and mark bills paid to add them to transactions.
- **Custom categories:** Create categories that match your spending.
- **Receipt and voice entry:** Scan receipts or enter expenses by voice where supported.
- **Shared money tools:** Split a bill and keep track of money lent or borrowed.
- **Alerts and app security:** Get in-app budget and bill reminders; protect access with an app PIN or biometrics where supported.
- **Export and sync:** Download transaction data as CSV. Optional Supabase sign-in syncs supported data across devices.

## Run locally

Requires Flutter 3.24+.

```bash
flutter pub get
flutter run
```

To build the web app:

```bash
flutter build web
```

## Supabase (optional)

1. Run [`supabase/schema.sql`](supabase/schema.sql) in your Supabase SQL Editor.
2. Copy `supabase.env.example` to `supabase.env` and add your project URL and **publishable** key. Keep this file private; it is git-ignored. Never use a `service_role` key in the app.
3. Run the app with credentials:

```bash
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_KEY
```

For GitHub Pages cloud sync, add `SUPABASE_URL` and `SUPABASE_ANON_KEY` under the repository's **Settings → Secrets and variables → Actions**. Without credentials, the app runs in local mode.

For Google sign-in and email verification setup, see the checklist at the end of [`supabase/schema.sql`](supabase/schema.sql).
