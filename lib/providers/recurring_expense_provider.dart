import 'dart:convert';
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/cloud_settings.dart';
import '../models/recurring_expense.dart';

class RecurringExpenseProvider extends ChangeNotifier {
  RecurringExpenseProvider() {
    _load();
    _settingsSub = CloudSettings.instance.changes.listen((_) => _load());
  }

  static const _key = SettingKey(
    'recurring_expenses',
    'spendsmart.recurring_expenses',
  );
  List<RecurringExpense> _items = [];
  bool _loaded = false;
  bool get isLoaded => _loaded;
  List<RecurringExpense> get items => List.unmodifiable(_items);
  List<RecurringExpense> get dueSoon =>
      _items
          .where(
            (e) =>
                e.active &&
                !e.nextDue.isAfter(DateTime.now().add(const Duration(days: 7))),
          )
          .toList()
        ..sort((a, b) => a.nextDue.compareTo(b.nextDue));
  StreamSubscription<void>? _settingsSub;

  Future<void> _load() async {
    await CloudSettings.instance.ensureLoaded();
    final raw = CloudSettings.instance.getString(_key);
    try {
      final decoded = raw == null ? null : jsonDecode(raw) as List<dynamic>;
      _items = decoded == null
          ? <RecurringExpense>[]
          : decoded
                .map(
                  (e) => RecurringExpense.fromJson(
                    Map<String, dynamic>.from(e as Map),
                  ),
                )
                .toList();
    } catch (_) {
      _items = [];
    }
    _loaded = true;
    notifyListeners();
  }

  Future<void> _save() async {
    final value = jsonEncode(_items.map((e) => e.toJson()).toList());
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key.prefs, value);
    await CloudSettings.instance.set(_key, value);
    notifyListeners();
  }

  Future<void> add(RecurringExpense item) async {
    _items = [item, ..._items];
    await _save();
  }

  Future<void> remove(String id) async {
    _items.removeWhere((e) => e.id == id);
    await _save();
  }

  Future<void> markPaid(RecurringExpense item) async {
    final now = DateTime.now();
    var next = _sameDayNextMonth(item.nextDue);
    while (next.isBefore(now)) {
      next = _sameDayNextMonth(next);
    }
    _items = _items
        .map((e) => e.id == item.id ? e.copyWith(nextDue: next) : e)
        .toList();
    await _save();
  }

  DateTime _sameDayNextMonth(DateTime date) {
    final year = date.month == 12 ? date.year + 1 : date.year;
    final month = date.month == 12 ? 1 : date.month + 1;
    final lastDay = DateTime(year, month + 1, 0).day;
    return DateTime(year, month, date.day.clamp(1, lastDay));
  }

  @override
  void dispose() {
    _settingsSub?.cancel();
    super.dispose();
  }
}
