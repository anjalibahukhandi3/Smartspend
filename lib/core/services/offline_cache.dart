import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OfflineCache {
  OfflineCache._();

  static final Map<String, Future<void>> _writes = {};

  static String _key(String table, String userId) =>
      'spendsmart_offline_v1_${userId}_$table';

  static Future<List<Map<String, dynamic>>> readRows(
    String table,
    String userId,
  ) async {
    final key = _key(table, userId);
    final pending = _writes[key];
    if (pending != null) await pending.catchError((_) {});
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((row) => row.cast<String, dynamic>())
          .toList();
    } catch (error) {
      debugPrint('Could not read offline $table cache: $error');
      return const [];
    }
  }

  static Future<void> replaceRows(
    String table,
    String userId,
    List<Map<String, dynamic>> rows,
  ) => _mutate(table, userId, (_) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(table, userId), jsonEncode(rows));
  });

  static Future<void> upsertRow(
    String table,
    String userId,
    Map<String, dynamic> row,
  ) => _mutate(table, userId, (key) async {
    final prefs = await SharedPreferences.getInstance();
    final rows = await _readRows(prefs, key);
    final id = row['id']?.toString() ?? row['key']?.toString();
    final index = rows.indexWhere(
      (existing) =>
          (existing['id']?.toString() ?? existing['key']?.toString()) == id,
    );
    if (index < 0) {
      rows.add(row);
    } else {
      rows[index] = row;
    }
    await prefs.setString(key, jsonEncode(rows));
  });

  static Future<void> deleteRow(String table, String userId, String id) =>
      _mutate(table, userId, (key) async {
        final prefs = await SharedPreferences.getInstance();
        final rows = await _readRows(prefs, key);
        rows.removeWhere(
          (row) => (row['id']?.toString() ?? row['key']?.toString()) == id,
        );
        await prefs.setString(key, jsonEncode(rows));
      });

  static Future<void> updateRow(
    String table,
    String userId,
    String id,
    Map<String, dynamic> values,
  ) => _mutate(table, userId, (key) async {
    final prefs = await SharedPreferences.getInstance();
    final rows = await _readRows(prefs, key);
    final index = rows.indexWhere(
      (row) => (row['id']?.toString() ?? row['key']?.toString()) == id,
    );
    if (index >= 0) {
      rows[index] = {...rows[index], ...values};
      await prefs.setString(key, jsonEncode(rows));
    }
  });

  static Future<void> updateRowsWhere(
    String table,
    String userId,
    String column,
    Object? value,
    Map<String, dynamic> values,
  ) => _mutate(table, userId, (key) async {
    final prefs = await SharedPreferences.getInstance();
    final rows = await _readRows(prefs, key);
    var changed = false;
    for (var index = 0; index < rows.length; index++) {
      if (rows[index][column] == value) {
        rows[index] = {...rows[index], ...values};
        changed = true;
      }
    }
    if (changed) await prefs.setString(key, jsonEncode(rows));
  });

  static Future<List<Map<String, dynamic>>> _readRows(
    SharedPreferences prefs,
    String key,
  ) async {
    final raw = prefs.getString(key);
    if (raw == null) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map>()
        .map((row) => row.cast<String, dynamic>())
        .toList();
  }

  static Future<void> _mutate(
    String table,
    String userId,
    Future<void> Function(String key) action,
  ) async {
    final key = _key(table, userId);
    final previous = _writes[key] ?? Future<void>.value();
    final next = previous
        .catchError((_) {})
        .then((_) => action(key))
        .catchError((Object error) {
          debugPrint('Could not update offline $table cache: $error');
        });
    _writes[key] = next;
    try {
      await next;
    } finally {
      if (identical(_writes[key], next)) _writes.remove(key);
    }
  }
}
