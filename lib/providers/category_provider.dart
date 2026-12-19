import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/cloud_settings.dart';
import '../data/sample_data.dart';
import '../models/category.dart';

class CategoryProvider extends ChangeNotifier {
  CategoryProvider() {
    _load();
    _settingsSub = CloudSettings.instance.changes.listen((_) => _load());
  }

  static const _key = SettingKey(
    'custom_categories',
    'spendsmart.custom_categories',
  );
  StreamSubscription<void>? _settingsSub;
  List<Category> _custom = [];
  List<Category> get categories => [
    ...SampleData.defaultCategories,
    ..._custom,
  ];

  Future<void> _load() async {
    await CloudSettings.instance.ensureLoaded();
    final raw = CloudSettings.instance.getString(_key);
    final prefs = await SharedPreferences.getInstance();
    final local = raw ?? prefs.getString(_key.prefs);
    try {
      final rows = local == null
          ? <dynamic>[]
          : jsonDecode(local) as List<dynamic>;
      _custom = rows.map((row) {
        final item = Map<String, dynamic>.from(row as Map);
        return Category(
          id: item['id'] as String,
          name: item['name'] as String,
          icon: Icons.sell_rounded,
          color: Color(item['color'] as int),
          isCustom: true,
        );
      }).toList();
    } catch (_) {
      _custom = [];
    }
    SampleData.customCategories = _custom;
    notifyListeners();
  }

  Future<void> add(String name, Color color) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    _custom.add(
      Category(
        id: 'custom_${DateTime.now().microsecondsSinceEpoch}',
        name: clean,
        icon: Icons.sell_rounded,
        color: color,
        isCustom: true,
      ),
    );
    SampleData.customCategories = _custom;
    await _persist();
  }

  Future<void> remove(String id) async {
    _custom.removeWhere((c) => c.id == id);
    SampleData.customCategories = _custom;
    await _persist();
  }

  Future<void> _persist() async {
    final json = jsonEncode(
      _custom
          .map((c) => {'id': c.id, 'name': c.name, 'color': c.color.toARGB32()})
          .toList(),
    );
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key.prefs, json);
    await CloudSettings.instance.set(_key, json);
    notifyListeners();
  }

  @override
  void dispose() {
    _settingsSub?.cancel();
    super.dispose();
  }
}
