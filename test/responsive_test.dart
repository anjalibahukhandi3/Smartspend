import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:spendsmart/app.dart';
import 'package:spendsmart/core/theme/app_colors.dart';
import 'package:spendsmart/core/theme/app_theme.dart';
import 'package:spendsmart/models/app_notification.dart';
import 'package:spendsmart/models/expense.dart';
import 'package:spendsmart/models/goal.dart';
import 'package:spendsmart/models/ledger_entry.dart';
import 'package:spendsmart/models/user_profile.dart';
import 'package:spendsmart/providers/auth_provider.dart';
import 'package:spendsmart/providers/budget_provider.dart';
import 'package:spendsmart/providers/currency_provider.dart';
import 'package:spendsmart/providers/expense_provider.dart';
import 'package:spendsmart/providers/goal_provider.dart';
import 'package:spendsmart/providers/income_provider.dart';
import 'package:spendsmart/providers/language_provider.dart';
import 'package:spendsmart/providers/lend_borrow_provider.dart';
import 'package:spendsmart/providers/notif_prefs_provider.dart';
import 'package:spendsmart/providers/notification_provider.dart';
import 'package:spendsmart/providers/savings_provider.dart';
import 'package:spendsmart/providers/theme_provider.dart';
import 'package:spendsmart/providers/user_provider.dart';
import 'package:spendsmart/screens/advice/smart_advice_screen.dart';
import 'package:spendsmart/screens/analytics/analytics_screen.dart';
import 'package:spendsmart/screens/auth/forgot_password_screen.dart';
import 'package:spendsmart/screens/auth/email_verification_screen.dart';
import 'package:spendsmart/screens/auth/login_screen.dart';
import 'package:spendsmart/screens/auth/register_screen.dart';
import 'package:spendsmart/screens/budgets/budget_overview_screen.dart';
import 'package:spendsmart/screens/budgets/edit_budget_screen.dart';
import 'package:spendsmart/screens/dashboard/main_shell.dart';
import 'package:spendsmart/screens/dev/motion_debug_screen.dart';
import 'package:spendsmart/screens/expenses/add_expense_screen.dart';
import 'package:spendsmart/screens/expenses/category_selection_screen.dart';
import 'package:spendsmart/screens/expenses/edit_expense_screen.dart';
import 'package:spendsmart/screens/expenses/expense_details_screen.dart';
import 'package:spendsmart/screens/expenses/receipt_scanner_screen.dart';
import 'package:spendsmart/screens/expenses/transactions_screen.dart';
import 'package:spendsmart/screens/expenses/voice_entry_screen.dart';
import 'package:spendsmart/screens/goals/add_money_screen.dart';
import 'package:spendsmart/screens/goals/create_goal_screen.dart';
import 'package:spendsmart/screens/goals/goal_details_screen.dart';
import 'package:spendsmart/screens/goals/savings_goals_screen.dart';
import 'package:spendsmart/screens/income/income_screen.dart';
import 'package:spendsmart/screens/lend_borrow/lend_borrow_screen.dart';
import 'package:spendsmart/screens/more/more_screen.dart';
import 'package:spendsmart/screens/notifications/notifications_screen.dart';
import 'package:spendsmart/screens/onboarding/onboarding_screen.dart';
import 'package:spendsmart/screens/onboarding/setup_screen.dart';
import 'package:spendsmart/screens/profile/edit_profile_screen.dart';
import 'package:spendsmart/screens/profile/profile_screen.dart';
import 'package:spendsmart/screens/settings/currency_selection_screen.dart';
import 'package:spendsmart/screens/settings/general_settings_screen.dart';
import 'package:spendsmart/screens/settings/language_selection_screen.dart';
import 'package:spendsmart/screens/settings/notification_preferences_screen.dart';
import 'package:spendsmart/screens/settings/theme_settings_screen.dart';
import 'package:spendsmart/screens/splash/splash_screen.dart';
import 'package:spendsmart/screens/split_bill/split_bill_screen.dart';

/// Layout audit.
///
/// Renders every screen with the real app font, the real wide-screen frame
/// (AppWidthFrame) and a full set of account data, at the form factors real
/// devices produce — including the status / navigation bars and the
/// keyboard, which eat height that an inset-free test never sees. A screen
/// fails when any RenderFlex overflows OR any other Flutter error is thrown
/// while it builds or lays out.
///
/// Tall, narrow phones and large system text were reported overflowing;
/// this test keeps that class of bug out.
///
/// BillCameraScreen is the only screen not listed: it initialises the camera
/// plugin in its initState, which cannot run headless (MissingPluginException),
/// and its layout is a full-bleed preview rather than a form.

/// One device shape. [top] / [bottom] are the system bars (logical pixels),
/// [keyboard] the on-screen keyboard height.
class _Config {
  const _Config(
    this.name,
    this.size, {
    this.textScale = 1.0,
    this.top = 0,
    this.bottom = 0,
    this.keyboard = 0,
  });

  final String name;
  final Size size;
  final double textScale;
  final double top;
  final double bottom;
  final double keyboard;
}

const _all = [
  // Old / small phone with 3-button navigation: 496 dp of usable height.
  _Config('small 320x568', Size(320, 568), top: 24, bottom: 48),
  // Tall narrow budget phone (720x1560 @2.25).
  _Config('narrow 320x693', Size(320, 693), top: 24, bottom: 48),
  // Modern 20:9 phone with gesture navigation.
  _Config('tall-narrow 360x800', Size(360, 800), top: 32, bottom: 24),
  // Same phone with the system font size turned up.
  _Config(
    'tall-narrow 360x800 text 1.3',
    Size(360, 800),
    textScale: 1.3,
    top: 32,
    bottom: 24,
  ),
  // Phone held sideways: the app is framed to 480 dp wide, very short.
  _Config('landscape 800x393', Size(800, 393), top: 24, bottom: 24),
  _Config('landscape 640x360', Size(640, 360), top: 24, bottom: 48),
  // Tablet / desktop browser window: framed to 480 dp.
  _Config('tablet 800x1280', Size(800, 1280), top: 24, bottom: 24),
  // Typing in a form: the keyboard covers the bottom ~280 dp.
  _Config('keyboard 360x640', Size(360, 640), top: 24, keyboard: 280),
];

/// The shapes an account with no data is checked at (the ones with the
/// least room); a filled account is checked at every shape above.
const _emptyDataConfigs = [0, 1, 2, 4];

/// Screen name -> builder taking the id of an existing expense and goal
/// (a made-up id in the empty-data run, so not-found paths are laid out too).
typedef _ScreenBuilder = Widget Function(String expenseId, String goalId);

const _missing = 'no-such-record';

final Map<String, _ScreenBuilder> _screens = {
  'SplashScreen': (_, __) => const SplashScreen(),
  'OnboardingScreen': (_, __) => const OnboardingScreen(),
  'SetupScreen': (_, __) => const SetupScreen(),
  'LoginScreen': (_, __) => const LoginScreen(),
  'RegisterScreen': (_, __) => const RegisterScreen(),
  'ForgotPasswordScreen': (_, __) => const ForgotPasswordScreen(),
  'SignupEmailVerificationScreen': (_, __) => const EmailVerificationScreen(
    email: 'new.user@example.com',
    fullName: 'New User',
    purpose: EmailVerificationPurpose.signup,
  ),
  'PasswordRecoveryScreen': (_, __) => const EmailVerificationScreen(
    email: 'user@example.com',
    purpose: EmailVerificationPurpose.recovery,
  ),
  'MainShell': (_, __) => const MainShell(),
  'AddExpenseScreen': (_, __) => const AddExpenseScreen(),
  'TransactionsScreen': (_, __) => const TransactionsScreen(),
  'ExpenseDetailsScreen': (expenseId, _) =>
      ExpenseDetailsScreen(expenseId: expenseId),
  'EditExpenseScreen': (expenseId, _) =>
      EditExpenseScreen(expenseId: expenseId),
  'CategorySelectionScreen': (_, __) => const CategorySelectionScreen(),
  'ReceiptScannerScreen': (_, __) => const ReceiptScannerScreen(),
  'VoiceEntryScreen': (_, __) => const VoiceEntryScreen(),
  'BudgetOverviewScreen': (_, __) => const BudgetOverviewScreen(),
  'EditBudgetScreen': (_, __) => const EditBudgetScreen(),
  'AnalyticsScreen': (_, __) => const AnalyticsScreen(),
  'SavingsGoalsScreen': (_, __) => const SavingsGoalsScreen(),
  'CreateGoalScreen': (_, __) => const CreateGoalScreen(),
  'GoalDetailsScreen': (_, goalId) => GoalDetailsScreen(goalId: goalId),
  'AddMoneyScreen': (_, goalId) => AddMoneyScreen(goalId: goalId),
  'SmartAdviceScreen': (_, __) => const SmartAdviceScreen(),
  'NotificationsScreen': (_, __) => const NotificationsScreen(),
  'ProfileScreen': (_, __) => const ProfileScreen(),
  'EditProfileScreen': (_, __) => const EditProfileScreen(),
  'GeneralSettingsScreen': (_, __) => const GeneralSettingsScreen(),
  'NotificationPreferencesScreen': (_, __) =>
      const NotificationPreferencesScreen(),
  'CurrencySelectionScreen': (_, __) => const CurrencySelectionScreen(),
  'ThemeSettingsScreen': (_, __) => const ThemeSettingsScreen(),
  'LanguageSelectionScreen': (_, __) => const LanguageSelectionScreen(),
  'SplitBillScreen': (_, __) => const SplitBillScreen(),
  'LendBorrowScreen': (_, __) => const LendBorrowScreen(),
  'IncomeScreen': (_, __) => const IncomeScreen(),
  'MoreScreen': (_, __) => const MoreScreen(),
  'MotionDebugScreen': (_, __) => const MotionDebugScreen(),
};

void main() {
  // Load the REAL app fonts so text metrics match production. Without this
  // the test font (Ahem) draws every glyph as a full-em square, which
  // over-states every width ~2x and reports overflows no device would hit.
  setUpAll(() async {
    const connectivityChannel = MethodChannel(
      'dev.fluttercommunity.plus/connectivity_status',
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(connectivityChannel, (_) async => null);

    Future<ByteData> load(String path) => rootBundle.load(path);
    final appFont = FontLoader('PlusJakartaSans')
      ..addFont(load('assets/fonts/PlusJakartaSans-Regular.ttf'))
      ..addFont(load('assets/fonts/PlusJakartaSans-Italic.ttf'));
    await appFont.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  for (final filled in [false, true]) {
    final state = filled ? 'with data' : 'empty';
    for (final entry in _screens.entries) {
      testWidgets('${entry.key} lays out cleanly [$state]', (tester) async {
        final data = (await tester.runAsync(() => _account(fill: filled)))!;
        final configs = filled
            ? _all
            : [for (final i in _emptyDataConfigs) _all[i]];
        final failures = <String>[];

        for (final config in configs) {
          final errors = await _render(tester, data, config, entry.value);
          for (final error in errors) {
            failures.add('${config.name}: $error');
          }
        }

        final status = failures.isEmpty ? 'OK' : 'FAIL';
        // Machine-readable line for the audit report.
        // ignore: avoid_print
        print('AUDIT|${entry.key}|$state|$status|${failures.join(' ;; ')}');
        expect(
          failures,
          isEmpty,
          reason:
              '${entry.key} [$state] layout problems — '
              '${failures.join('\n')}',
        );
      });
    }
  }
}

/// An account to render with. With [fill] false every list starts empty,
/// exactly like a fresh install.
Future<_Account> _account({required bool fill}) async {
  final account = _Account(fill: fill);
  // Let the providers finish restoring whatever is stored on the device
  // before adding anything, so the restore cannot overwrite the data below.
  await Future<void>.delayed(const Duration(milliseconds: 50));
  return account;
}

/// Every provider the screens read, plus the data an active account has.
class _Account {
  _Account({required bool fill}) {
    if (fill) _fill();
  }

  final theme = ThemeProvider();
  final currency = CurrencyProvider();
  final expenses = ExpenseProvider();
  final budget = BudgetProvider();
  final goals = GoalProvider();
  final notifications = NotificationProvider();
  final savings = SavingsProvider();
  final auth = AuthProvider();
  final notifPrefs = NotifPrefsProvider();
  final user = UserProvider();
  final language = LanguageProvider();
  final income = IncomeProvider();
  final ledger = LendBorrowProvider();

  /// [child] under every provider the screens read.
  Widget wrap(Widget child) => MultiProvider(
    providers: [
      ChangeNotifierProvider<ThemeProvider>.value(value: theme),
      ChangeNotifierProvider<CurrencyProvider>.value(value: currency),
      ChangeNotifierProvider<ExpenseProvider>.value(value: expenses),
      ChangeNotifierProvider<BudgetProvider>.value(value: budget),
      ChangeNotifierProvider<GoalProvider>.value(value: goals),
      ChangeNotifierProvider<NotificationProvider>.value(value: notifications),
      ChangeNotifierProvider<SavingsProvider>.value(value: savings),
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<NotifPrefsProvider>.value(value: notifPrefs),
      ChangeNotifierProvider<UserProvider>.value(value: user),
      ChangeNotifierProvider<LanguageProvider>.value(value: language),
      ChangeNotifierProvider<IncomeProvider>.value(value: income),
      ChangeNotifierProvider<LendBorrowProvider>.value(value: ledger),
    ],
    child: child,
  );

  static const expenseId = 'audit-expense';
  static const goalId = 'audit-goal';

  /// Realistic records with deliberately long titles and large amounts —
  /// the content that makes rows overflow on real phones.
  void _fill() {
    final now = DateTime.now();
    final id = DateTime.now().microsecondsSinceEpoch;
    for (final e in [
      Expense(
        id: expenseId,
        title: 'Monthly hostel rent and shared utility bills',
        amount: 48250.5,
        categoryId: 'bills',
        date: now,
        note: 'Paid to the landlord in cash at the start of the month.',
      ),
      Expense(
        id: '${id}e2',
        title: 'Grocery run for the whole week at the supermarket',
        amount: 4375.25,
        categoryId: 'groceries',
        date: now.subtract(const Duration(days: 1)),
      ),
      Expense(
        id: '${id}e3',
        title: 'Lunch with classmates at the university cafeteria',
        amount: 850,
        categoryId: 'food',
        date: now.subtract(const Duration(days: 2)),
      ),
      Expense(
        id: '${id}e4',
        title: 'Taxi to the airport for the semester break flight',
        amount: 2340,
        categoryId: 'transport',
        date: now.subtract(const Duration(days: 9)),
      ),
      Expense(
        id: '${id}e5',
        title: 'Movie night tickets and popcorn',
        amount: 1875,
        categoryId: 'entertainment',
        date: now.subtract(const Duration(days: 20)),
      ),
      Expense(
        id: '${id}e6',
        title: 'Wireless headphones with noise cancelling',
        amount: 12999,
        categoryId: 'shopping',
        date: now.subtract(const Duration(days: 40)),
      ),
    ]) {
      expenses.addExpense(e);
    }
    budget.updateBudget(65000);
    goals
      ..addGoal(
        Goal(
          id: goalId,
          name: 'Emergency fund for unexpected medical costs',
          icon: Icons.savings_rounded,
          targetAmount: 150000,
          savedAmount: 87500.5,
          monthlySaving: 10000,
          targetDate: now.add(const Duration(days: 180)),
        ),
      )
      ..addGoal(
        Goal(
          id: '${id}g2',
          name: 'New laptop',
          icon: Icons.laptop_rounded,
          targetAmount: 250000,
          savedAmount: 250000,
          monthlySaving: 15000,
          targetDate: now.add(const Duration(days: 400)),
        ),
      );
    const kinds = NotificationType.values;
    for (var i = 0; i < 6; i++) {
      notifications.push(
        kinds[i % kinds.length],
        title: i.isEven
            ? 'You have used 80% of your monthly budget'
            : 'Weekly savings reminder: your monthly plan is not met yet',
        body: i.isEven
            ? 'Food & Dining is your top category this month. Consider cooking at home to stay within budget.'
            : 'Adding Rs. 2,500 would keep your emergency fund on track for the target date.',
        icon: Icons.notifications_rounded,
        color: AppColors.primaryIndigo,
        timeAgo: i.isEven ? '2h ago' : 'Yesterday',
      );
    }
    income
      ..setJobIncome(85000)
      ..addEarning('Freelance mobile app design project', 23750.75)
      ..addEarning('Tutoring', 8000);
    ledger
      ..add(
        LedgerEntry(
          id: '${id}l1',
          person: 'Muhammad Ahmed',
          amount: 5750.5,
          date: now.subtract(const Duration(days: 3)),
          direction: LedgerDirection.given,
          note: 'Lunch and taxi fare',
        ),
      )
      ..add(
        LedgerEntry(
          id: '${id}l2',
          person: 'Ayesha Khan',
          amount: 12000,
          date: now.subtract(const Duration(days: 8)),
          direction: LedgerDirection.taken,
        ),
      )
      ..add(
        LedgerEntry(
          id: '${id}l3',
          person: 'Bilal Hassan',
          amount: 500,
          date: now.subtract(const Duration(days: 30)),
          direction: LedgerDirection.given,
          settled: true,
        ),
      );
    user.updateUser(
      UserProfile(
        fullName: 'Anjali',
        email: 'anjali@example.com',
        phone: '+92 300 1234567',
        occupation: 'Student',
        joinDate: 'January 2026',
        monthlyIncome: 85000,
        streakDays: 14,
        healthScore: 82,
      ),
    );
    savings.setPlan(enabled: true, amount: 12000);
  }
}

/// Renders [build] at [config] and returns every Flutter error reported
/// while doing so, as short one-line descriptions.
Future<List<String>> _render(
  WidgetTester tester,
  _Account account,
  _Config config,
  _ScreenBuilder build,
) async {
  final view = tester.view;
  view.devicePixelRatio = 1.0;
  view.physicalSize = config.size;
  view.padding = FakeViewPadding(top: config.top, bottom: config.bottom);
  view.viewPadding = FakeViewPadding(top: config.top, bottom: config.bottom);
  view.viewInsets = FakeViewPadding(bottom: config.keyboard);
  tester.platformDispatcher.textScaleFactorTestValue = config.textScale;
  addTearDown(() {
    view.reset();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });

  final errors = <FlutterErrorDetails>[];
  final previous = FlutterError.onError;
  FlutterError.onError = errors.add;
  try {
    await tester.pumpWidget(
      account.wrap(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          builder: (context, child) => child == null
              ? const SizedBox.shrink()
              : AppWidthFrame(child: child),
          home: build(_Account.expenseId, _Account.goalId),
        ),
      ),
    );
    // Walk the entrance and chart animations out (~2s of fake time).
    // Fixed pumps, not pumpAndSettle: some screens loop animations forever
    // (the voice orb) and would never settle.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  } finally {
    FlutterError.onError = previous;
  }
  return [for (final e in errors) _describe(e)];
}

/// One line per error: what overflowed by how much, plus the source line
/// of the widget responsible; other errors keep their first sentence.
String _describe(FlutterErrorDetails details) {
  final text = details.toString();
  final overflow = RegExp(r'overflowed by (\S+) pixels on the (\w+)')
      .firstMatch(text);
  if (overflow != null) {
    var where = '';
    const marker = 'The relevant error-causing widget was:';
    final start = text.indexOf(marker);
    if (start >= 0) {
      final widgetLine = text
          .substring(start + marker.length)
          .split('\n')
          .map((l) => l.trim())
          .firstWhere((l) => l.contains('file://'), orElse: () => '');
      final file = RegExp(r'([-\w]+\.dart):(\d+)').firstMatch(widgetLine);
      if (file != null) where = ' ${file.group(1)}:${file.group(2)}';
    }
    return 'OVERFLOW ${overflow.group(1)}px ${overflow.group(2)}$where';
  }
  final message = details.exceptionAsString().split('\n').first.trim();
  final context = details.context?.toDescription() ?? '';
  final brief = context.length > 110
      ? '${context.substring(0, 110)}…'
      : context;
  return 'ERROR $message <$brief>';
}
