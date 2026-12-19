# SpendSmart — Mobile Application Development Project Report

**Project version:** 3.0.0
**Course:** Mobile Application Development — Final Semester Project
**Student:** Anjali
**Registration/Roll number:** [Enter registration number]
**Instructor:** [Enter instructor name]
**Institution:** [Enter institution name]
**Submission date:** [Enter submission date]

> Complete the student details and insert screenshots from the final application before submitting this report. The implementation and test statements below are based on the repository and commands run for this report.

## Abstract

SpendSmart is a cross-platform personal-finance application for recording expenses, planning budgets, tracking income, and working toward savings goals. It is implemented in Flutter and Dart. Provider manages shared application state, while Supabase can provide account authentication, a PostgreSQL database, file storage, and real-time updates. The application also includes local caching and a queued-write service for account data when the network is unavailable. Platform-specific integrations support receipt text recognition and speech-based expense entry. The interface is designed to adapt to phone, tablet, landscape, and web layouts.

## 1. Introduction and Problem Statement

People who manage expenses manually may find it difficult to see where money goes, compare spending with a monthly limit, or follow a savings plan. Records spread across notes or spreadsheets can also become difficult to update and review. SpendSmart brings these activities into one application and presents the resulting data as transaction lists, budget progress, charts, and goal progress.

**Problem statement:** Users need a convenient way to enter and review everyday financial records, understand their spending against a budget, and keep a savings target visible across sessions and devices.

### 1.1 Aim and objectives

- Provide a functional mobile-first application for personal expense tracking.
- Let users create, read, update, and delete expense records.
- Summarize expenses by period and category and compare spending with a budget.
- Record income and track progress toward savings goals.
- Support account-based data separation and cloud synchronization when Supabase is configured.
- Provide validation, useful empty states, error feedback, and responsive layouts.
- Support faster expense entry through voice transcription and receipt OCR, with user review before saving.

### 1.2 Target users and expected benefits

The primary users are students and individuals who want to track personal spending, plan a budget, record informal lending, or save toward a target. The expected benefit is a single, understandable view of their financial activity and progress. SpendSmart is a tracking aid; it does not provide banking, investment, or tax advice.

## 2. Requirements and Scope

### 2.1 Functional requirements

| ID | Requirement |
|---|---|
| FR-01 | Users can register, sign in, recover access, and verify email when the Supabase email configuration is enabled. Google sign-in is available when OAuth is configured. |
| FR-02 | Users can record, view, edit, search, filter, and delete expenses. |
| FR-03 | The dashboard and analytics display data-driven totals, category breakdowns, trends, and budget progress. |
| FR-04 | Users can set a monthly budget and record job or other income. |
| FR-05 | Users can create savings goals, select a target date and saving frequency, and add savings toward a goal. |
| FR-06 | Users can record lend/borrow entries and mark eligible entries as settled. |
| FR-07 | The application provides notification preferences and an in-app notification inbox for budget, savings, and goal events. |
| FR-08 | Users can adjust profile and app settings, including theme, language, and display currency. |
| FR-09 | Voice and receipt scanning prefill data for the user to review; extracted data is not saved automatically. |

### 2.2 Non-functional requirements

- **Usability:** clear labels, readable typography, input validation, feedback, and empty states.
- **Responsiveness:** layouts adapt to small and tall phones, large phones, tablets, landscape, and web viewports.
- **Security:** cloud rows are associated with a signed-in user and protected by Supabase Row Level Security policies.
- **Availability:** cached account data and queued cloud writes support temporary connection loss.
- **Maintainability:** screens, providers, models, repositories, shared widgets, and services are grouped by responsibility.

### 2.3 Project scope

The application covers personal finance tracking. It does not connect to bank accounts, process payments, issue financial advice, or provide scheduled operating-system push notifications. Notifications described here are in-app inbox messages.

### 2.4 Input validation, errors, and feedback

| Workflow | Validation / failure handling | User feedback |
|---|---|---|
| Sign in / registration | Required fields, email format, password rules, auth-provider errors, and email-code errors are handled by the auth flow. | Inline field feedback and readable authentication messages. |
| Add expense | Amount must be valid and greater than zero; a category is required. An empty title falls back to the selected category label. | Save remains disabled until the required values are present; save confirmation includes a short Undo action. |
| Create savings goal | Goal name and positive amount are required; date picker only allows a future date within its configured range. | Validation appears at the relevant field; target-based schedule amounts update when amount/date/schedule changes. |
| Receipt / voice entry | OCR or speech may misread content; unsupported permissions, missing OCR engine, or recognition failure do not auto-save a record. | Candidate data is shown for review and correction before the expense form is saved. |
| Cloud persistence | A failed network write is cached and queued for retry; data queries can fall back to account cache. | The app remains usable with cached data; transient network failure does not discard queued writes. |
| Empty lists | Empty expense, goal, or notification collections are handled explicitly. | Screens show an empty-state message and the next useful action. |

### 2.5 Software Requirements Specification (SRS)

#### 2.5.1 Purpose and system boundary

This SRS describes what SpendSmart does and the conditions it depends on. SpendSmart records and summarizes information entered by the user. The system does not connect to a bank, move money, or independently verify a user's financial records. Supabase, when configured, stores account data and handles authentication; Flutter screens and providers perform the user-facing workflows.

#### 2.5.2 Users and operating environment

- **Primary user:** a person who wants to record expenses, set a monthly budget, track income, or save toward a goal.
- **Supported build targets:** Android and Flutter web. Android ARM64 release and web builds were produced for this version. iOS dependencies exist, but an iOS build was not verified for this report.
- **Network assumptions:** expense entry and viewing cached account data can work with intermittent connectivity; new account sign-in, Google OAuth, email delivery, and cloud refresh need a network.
- **External setup:** cloud authentication requires Supabase configuration. Email codes require correct email templates and a working sender. Google sign-in requires OAuth credentials and redirect URLs.

#### 2.5.3 System functions

1. Authenticate a user or start the configured local demo flow.
2. Guide a first-time user through tutorial and income/budget setup.
3. Create, read, update, delete, search, and summarize expense records.
4. Manage monthly budget and income information.
5. Create a savings goal, calculate daily/weekly/monthly saving suggestions from its target and date, and track contributions.
6. Record informal lending/borrowing and split a shared bill.
7. Present charts, transaction lists, in-app notifications, and settings.
8. Offer receipt OCR and speech-based entry as reviewable suggestions.

#### 2.5.4 Data requirements and business rules

- Expense records contain an ID, title, amount, category, date, optional note, and account owner.
- Goals contain a name, target amount, saved amount, target date, selected saving frequency, and monthly-equivalent saving plan.
- Income and ledger records are associated with a user; notification records contain a type, message, and read state.
- Required monetary values must parse as positive numbers. A category is required for an expense; an empty expense title uses the selected category name.
- The goal suggestion uses remaining whole calendar days `D` until the target date: daily = target ÷ `D`; weekly = target ÷ `ceil(D ÷ 7)`; monthly = target ÷ `ceil(D ÷ 30.4375)`. These are planning estimates, not bank transfers.
- Totals and charts are derived from provider data so they reflect the current records rather than separate hard-coded totals.

#### 2.5.5 External interfaces and dependencies

| Interface | Purpose | Requirement / constraint |
|---|---|---|
| Supabase Auth and database | Account authentication and user-scoped cloud data | Project URL/key, SQL schema, RLS policies, and provider settings must be configured. |
| Email provider | Sign-up and recovery OTP email | Correct Supabase OTP templates and functioning SMTP/email delivery are required. |
| Google OAuth | Google account sign-in | Google client credentials and allowed redirect URLs are required. |
| Camera / image picker | Capture or select receipt photos | Device/browser permission and supported hardware are required. |
| ML Kit / Tesseract.js | Extract receipt text | Mobile uses ML Kit; web loads Tesseract.js from a CDN. Results need user review. |
| speech_to_text | Speech-based expense entry | Browser/device speech service and microphone permission are required. |
| local_auth | Device biometrics | Supported Android/iOS device security hardware and OS permission are required. |

#### 2.5.6 Requirement coverage and verification

| Guideline requirement | Status for version 3.0.0 | Evidence / remaining condition |
|---|---|---|
| Functional application with a clear purpose | **Implemented** | Expense, budget, income, goals, and finance utilities. |
| At least four meaningful screens | **Implemented** | Authentication, dashboard, expense, analytics, goals, and supporting screens. |
| Working navigation | **Implemented** | Main shell, routes, and screen-flow diagram; responsive widget audit passes. |
| Consistent and responsive UI | **Verified in widget layout audit** | 95 tests pass across small/tall phone, landscape, tablet/web, keyboard, and text-scale cases. Physical-device visual review remains advisable. |
| At least two meaningful input workflows | **Implemented** | Expense, account, budget/income, and goal forms; search/filter controls. |
| Input validation and feedback | **Implemented** | Validators, disabled invalid save states, auth errors, and confirmation messages. More invalid-input-specific automated tests can be added. |
| Functional application logic | **Implemented** | Provider calculations, budget/goal logic, data parsing, and update flows. |
| Dynamic list or data view | **Implemented** | Transactions, goals, income, ledger, notifications, and charts use provider data. |
| Data operations (CRUD as appropriate) | **Implemented** | Expense and other feature repositories/providers; add-expense workflow is automated-tested. |
| Persistence after restart | **Implemented with account setup** | Supabase persistence, account-scoped cache, and sync queue; live backend round-trip still needs a configured account test. |
| State updates reflected in UI | **Implemented** | Provider `notifyListeners` drives dependent screens and aggregates. |
| Relevant external integration | **Implemented, configuration-dependent** | Supabase, camera/OCR, speech, connectivity, and device biometrics; external accounts/permissions must be enabled. |
| Error/empty-state handling | **Implemented** | Validation, fallback/cache paths, explicit empty states, and user review before parsed data is saved. |
| Runnable delivery | **Build verified** | Web build and Android ARM64 APK built. APK is debug-signed for testing; device installation and Play Store signing are still required for submission. |
| References and third-party acknowledgements | **Included** | Section 11 and package links. |

## 3. Application Flow and Design

### 3.1 Screen-flow diagram

```mermaid
flowchart TD
    A[Splash] --> B{Signed in?}
    B -- No --> C[Sign in]
    C --> D[Register]
    D --> E{Verify email}
    E -- Verify --> F[First-run tutorial]
    E -- Skip --> C
    C -- Successful sign in --> G{Setup complete?}
    F --> H[Income and budget setup]
    H --> I[Main application]
    G -- No --> H
    G -- Yes --> I
    I --> J[Home dashboard]
    I --> K[Activity / transactions]
    I --> L[Analytics]
    I --> M[More]
    J --> N[Add expense / scan / voice]
    M --> O[Goals, budgets, income, lend & borrow, profile, settings]
```

### 3.2 Main navigation

The main shell uses a bottom navigation bar for **Home**, **Activity**, **Analytics**, and **More**. The central add button opens the expense form. Profile, goal, budget, income, notification, and settings screens are opened from the relevant dashboard actions or More section. Navigation is implemented with Flutter routes and an `IndexedStack`-based shell that preserves tab state.

### 3.3 Basic interface wireframes

These low-fidelity layouts describe the implemented structure; they are not screenshots.

```text
HOME DASHBOARD                 ADD EXPENSE
┌──────────────────────┐       ┌──────────────────────┐
│ Greeting / Profile   │       │ App bar / Back       │
│ Monthly budget + ring│       │ Amount               │
│ Spent / Remaining    │       │ Title (optional)     │
│ Weekly spending graph│       │ Category selector   │
│ Recent transactions │       │ Date / Note          │
│                      │       │ Fixed Save / Undo    │
│ Floating bottom nav  │       └──────────────────────┘
└──────────────────────┘

FIRST-RUN SETUP                 ANALYTICS
┌──────────────────────┐       ┌──────────────────────┐
│ Monthly income       │       │ Daily/Weekly/Monthly │
│ Savings plan         │       │ Spending trend chart │
│ Monthly budget       │       │ Category donut       │
│ Continue             │       │ Summary / insights   │
└──────────────────────┘       └──────────────────────┘
```

On small widths, forms use a vertical scroll view, button areas remain reachable, chart legends wrap, and summary values can scale down instead of extending past their cards. The responsive audit covers narrow/tall phones, landscape, tablet/web, keyboard insets, and larger text.

### 3.4 Screenshot evidence

The semester guidelines require screenshots. Add genuine screenshots from the final build in the following slots; do not use mockups as evidence of working features.

| Figure | Screen to capture | Suggested evidence |
|---|---|---|
| 1 | Sign in / registration | Input validation and auth actions |
| 2 | First-run setup | Income and budget entry |
| 3 | Home dashboard | Budget progress and recent activity |
| 4 | Add expense | Category selection, save confirmation, and Undo |
| 5 | Analytics | Period selector and category-colored spending donut |
| 6 | Savings goals | Target date and daily/weekly/monthly estimate selection |
| 7 | Notifications | In-app alerts and read state |
| 8 | Responsive view | Narrow/tall phone or emulator layout |

## 4. Main Screens and Features

- **Authentication and onboarding:** sign-in, registration, email-code verification, password recovery, tutorial, and initial income/budget setup. Cloud email and OAuth features require matching Supabase and provider configuration.
- **Home dashboard:** monthly budget card with progress ring, spending summaries, recent expenses, quick actions, and spending charts.
- **Expenses and activity:** validated expense form, transaction list, search/filter controls, detail/edit/delete operations, voice entry, and receipt scanning.
- **Analytics:** daily, weekly, and monthly summaries, trend chart, category-colored donut, average daily spending, and highest-spend insights.
- **Budgets and income:** monthly budget overview/editing and job/other income records. The budget can be recalculated from income and planned savings when auto-budget is enabled.
- **Savings goals:** goals have a target amount and date. The create form calculates daily, weekly, and monthly estimates and lets the user select a schedule. Goal progress and milestone events are shown in the app.
- **Lend and borrow / split bill:** track informal amounts given or taken and calculate a bill split with tips.
- **Notifications and settings:** in-app notifications and user-selectable preferences, profile, currency display, language, theme, app lock, and biometrics where supported by the device.

## 5. Technical Design and Code Organization

### 5.1 Architecture

```mermaid
flowchart LR
    UI[Flutter screens and reusable widgets] --> P[Provider ChangeNotifier state]
    P --> M[Models and derived calculations]
    P --> R[Repositories]
    R --> C[Per-user local cache]
    R --> Q[Offline write queue]
    R --> S[Supabase Auth, PostgreSQL, Storage, Realtime]
    UI --> X[Platform services: OCR, camera, speech, biometrics]
    P --> N[In-app notification provider and SmartAlerts]
```

### 5.2 Main code components

| Area | Repository location | Responsibility |
|---|---|---|
| App entry and dependency wiring | `lib/main.dart`, `lib/app.dart` | Initialize services, register providers, set themes and wide-screen frame. |
| Screens | `lib/screens/` | Present authentication, dashboard, expense, analytics, goal, and settings workflows. |
| Shared state | `lib/providers/` | Hold application state, expose mutations, and notify listening widgets. |
| Data models | `lib/models/` | Represent expenses, goals, budgets, income, notifications, and ledger entries. |
| Cloud data access | `lib/data/repositories/` | Map models to Supabase rows and perform account-scoped reads/writes. |
| Offline support | `lib/core/services/offline_cache.dart`, `sync_queue.dart` | Cache account rows and retry pending writes. |
| Receipt extraction | `lib/core/services/ocr/` | Use ML Kit on Android/iOS and Tesseract.js on web. |
| Voice parsing | `lib/core/services/voice_expense_parser.dart` | Extract a possible amount/category/title from recognized speech for review. |
| Alerts | `lib/core/services/smart_alerts.dart` | Evaluate budget thresholds, savings reminders, and goal milestones. |

### 5.3 State and data flow

Screens read provider state with Provider. For example, adding an expense calls `ExpenseProvider.addExpense`; the provider updates its list, starts repository persistence, and calls `notifyListeners()`. Dashboard, transaction, budget, and analytics widgets then rebuild from the same state. This avoids maintaining separate copies of totals in each screen.

## 6. Data Management and External Integrations

### 6.1 Data entities and operations

| Entity | Example fields | Main operations |
|---|---|---|
| Expense | ID, title, amount, category, date, note, user ID | Create, list, update, delete, filter, aggregate |
| Budget | User ID, monthly limit | Read and update |
| Goal | Name, target/saved amounts, date, saving frequency | Create, list, update progress, delete |
| Income | Source, amount, date, type | Create, list, update, delete |
| Ledger entry | Person, amount, direction, date, settled state | Create, list, settle, delete |
| Notification | Type, title, message, read state | Create, list, mark read |
| Profile/settings | Account profile and preference values | Read and update |

Supabase tables use `user_id` and Row Level Security policies. Account data is cached in `SharedPreferences` using account-specific keys; queued writes are replayed when connectivity is restored or the app resumes. The database setup is documented in `supabase/schema.sql`; the goal-frequency column also has a migration in `supabase/migrations/`.

### 6.2 External services and packages

- **Supabase:** authentication, Postgres data, storage for avatars, and realtime table updates. Email OTP templates, SMTP, Google OAuth credentials, redirect URLs, and SQL schema must be configured in the Supabase project for those flows to operate.
- **Google ML Kit Text Recognition:** on-device receipt text extraction on Android/iOS.
- **Tesseract.js:** web receipt text extraction; its engine is loaded from a CDN.
- **speech_to_text:** platform/browser speech recognition for voice expense entry.
- **camera / image_picker:** capture or select a receipt image.
- **connectivity_plus:** detect network changes for queued cloud writes.
- **local_auth:** device biometrics where the platform supports them.
- **Provider, fl_chart, shared_preferences, intl:** state management, charts, local preferences/cache, and currency/date formatting.

Extracted voice/OCR content is a suggestion and requires review before the app saves an expense. The displayed currency can be changed; this is formatting and does not convert stored values using exchange rates.

## 7. Complex Computing Problem Characteristics

The following three characteristics are selected because they are reflected in implemented application decisions, rather than being claimed solely because a package is present.

| CCPC | Challenge and why it applies | Analysis and design decision | Implementation and evidence |
|---|---|---|---|
| **CCPC1 — Range of conflicting requirements** | The app must be usable on narrow phones while presenting financial summaries; it also needs account privacy, offline access, and cloud synchronization. These requirements compete for space, availability, simplicity, and security. | A cloud-only design would be unavailable during network loss, while unrestricted local/shared data would undermine account separation. Use responsive constraints, shared provider state, per-user caching, RLS, and a retry queue. | `lib/app.dart` constrains wide layouts; `lib/core/services/offline_cache.dart` and `sync_queue.dart` handle cache/retry; `supabase/schema.sql` defines account policies. `test/responsive_test.dart` covers small/tall/landscape/tablet/keyboard form factors. |
| **CCPC3 — Depth of knowledge required** | Financial records need consistent derived totals and safe updates across several screens; authentication and asynchronous persistence can fail independently. OCR/speech output can also be inaccurate. | Keep data models and provider mutations as the source of truth, isolate database mapping in repositories, validate input, and require user confirmation for parsed receipt/voice content. | `ExpenseProvider` derives aggregates; `ExpenseRepository` maps records; `AuthProvider` handles cloud/local account modes; `bill_text_parser.dart` and `voice_expense_parser.dart` produce reviewable values. `test/app_test.dart` exercises expense entry. |
| **CCPC8 — Interdependence** | A single expense affects dashboard totals, budgets, charts, transaction lists, and potentially alerts. Cloud events may originate on another device. | Use providers as shared state boundaries and repositories for persistence; debounce remote table changes so multiple updates cause one refresh. | `lib/main.dart` wires providers and `SmartAlerts`; `SupabaseService` publishes realtime table changes; feature repositories persist each data type. The web build and responsive audit demonstrate app integration and screen construction. |

## 8. Testing and Quality Assurance

Testing was run in the repository on **14 December 2026**. Automated widget tests are not a substitute for final physical-device demonstration.

| Test / check | Result | Details |
|---|---|---|
| `flutter build web --no-pub` | **Pass** | Version 3.0.0 web release bundle compiled to `build/web`. |
| `dart run tool/build_apk.dart arm64` | **Pass** | Built the Android ARM64 release APK at `release/SpendSmart-3.0.0-arm64.apk`. It uses the project’s current debug signing configuration and is for testing, not Play Store upload. |
| `flutter test test/app_test.dart --reporter expanded` | **Pass** | 2 tests passed, including app boot and add-expense workflow. |
| `flutter test --reporter expanded` | **Pass** | All 95 tests passed. The connectivity event channel is mocked in the widget-test environment; responsive layouts reported `OK` across empty and populated data scenarios. |
| `flutter analyze --no-pub` | **Review needed** | Analyzer reported project-wide lint/deprecation diagnostics. Review the analyzer output before a final production submission; do not treat a successful web build as proof that all lints are clear. |
| Manual Android/device checks | **Pending** | Confirm camera/OCR, voice permissions, biometrics, email delivery/OAuth configuration, and narrow-device appearance on a physical device or emulator. |

### 8.1 Representative test scenarios

1. Launch the app and confirm the first screen renders.
2. Enter a valid expense, choose a category, save, and confirm it appears in activity and dashboard summaries.
3. Try missing or invalid required values and confirm the form prevents invalid saves.
4. Render important screens in the responsive audit at 320×568, 320×693, 360×800 (including 1.3 text scale), landscape, tablet, and keyboard-inset configurations.
5. Build the Flutter web target and launch it in Chrome.
6. With Supabase configured, verify registration/OTP, Google OAuth, create/update/delete operations, offline retry, and row isolation with two accounts.

Scenarios 1–5 have automated or build evidence as listed in the table. Scenario 6 and physical-device checks require project credentials and live test accounts; they are not claimed as passed by this report.

## 9. Known Limitations and Configuration Requirements

- Email confirmation and password recovery depend on Supabase email templates using the OTP token and a working email sender/SMTP configuration. Supabase rate limits may affect repeated test registrations.
- Google sign-in requires OAuth credentials and matching Supabase redirect URLs. Apple sign-in remains a placeholder in the current project.
- Goal, expense, and other account records sync to Supabase only when the database schema is installed and a valid signed-in account is used. Run the documented migration for the goal saving-frequency field on an existing project.
- The current Android release signing configuration uses the debug key. A Play Store release requires a private release keystore and corresponding signing configuration.
- SmartAlerts create in-app inbox entries; they are not scheduled Android/iOS push notifications when the app is closed.
- Web OCR depends on the Tesseract.js CDN being reachable. Mobile camera, speech, and biometrics require device/browser permissions and supported hardware.
- Physical-device verification of camera, voice, biometrics, and live cloud operations remains necessary.

## 10. Setup and Demonstration

1. Install Flutter/Dart and Android Studio (for Android emulator/device support).
2. From the repository root run `flutter pub get`.
3. For web testing run `flutter run -d chrome` or `flutter run -d chrome --web-port=5000`.
4. For Android run `flutter run` with an emulator or connected device selected. A test APK is available at `release/SpendSmart-3.0.0-arm64.apk`.
5. Configure Supabase credentials and its schema, email templates, and OAuth provider before demonstrating cloud auth/sync. Keep private credentials out of the repository; use environment/build defines or the documented CI secrets.
6. Capture screenshots from the final app and fill in the cover-page identity fields before submission.
7. Repository: <https://github.com/anjalibahukhandi3/Smartspend> (confirm the instructor has access before submission).

## 11. References and Acknowledgements

The application uses the Flutter/Dart ecosystem and the third-party packages listed in `pubspec.yaml`. The following documentation was consulted for framework/service and package behavior:

1. Flutter documentation — <https://docs.flutter.dev/>
2. Provider package — <https://pub.dev/packages/provider>
3. fl_chart package — <https://pub.dev/packages/fl_chart>
4. Supabase Flutter quickstart — <https://supabase.com/docs/guides/getting-started/quickstarts/flutter>
5. Google ML Kit Text Recognition — <https://pub.dev/packages/google_mlkit_text_recognition>
6. speech_to_text — <https://pub.dev/packages/speech_to_text>
7. camera — <https://pub.dev/packages/camera>
8. image_picker — <https://pub.dev/packages/image_picker>
9. connectivity_plus — <https://pub.dev/packages/connectivity_plus>
10. local_auth — <https://pub.dev/packages/local_auth>
11. shared_preferences — <https://pub.dev/packages/shared_preferences>
12. intl — <https://pub.dev/packages/intl>

The interface uses Flutter Material widgets/icons and the bundled Plus Jakarta Sans font. Third-party service and package behavior remains subject to their respective licenses and configuration requirements. This report describes the code in the SpendSmart repository; student authorship and contribution details should be completed truthfully by the submitting student.

## 12. Final Submission Checklist

- [ ] Fill in student, instructor, institution, and submission-date fields.
- [ ] Insert screenshots captured from the current 3.0.0 build.
- [ ] Review and explain each listed feature and CCPC during the viva.
- [ ] Apply and verify Supabase SQL migrations if demonstrating cloud data.
- [ ] Run the final Android build on an emulator or phone and verify device-only integrations.
- [ ] Confirm the listed GitHub repository URL and instructor access.
