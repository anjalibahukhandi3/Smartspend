import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/offline_cache.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/sync_queue.dart';
import '../../models/goal.dart';

/// Mirrors the savings goals to the Supabase `goals` table.
/// The IconData is stored as its numeric codepoint (MaterialIcons).
/// No-op (and never throws) when Supabase is not configured.
class GoalRepository {
  static const _table = 'goals';
  static const _timeout = Duration(seconds: 8);

  SupabaseClient? get _client => SupabaseService.instance.client;

  /// The signed-in user's id (null until someone logs in). Every row is
  /// tagged with it and every query filters by it — the per-user RLS
  /// policies in supabase/schema.sql enforce the same rule server-side.
  String? get _uid => _client?.auth.currentUser?.id;

  /// Loads all goals, oldest insert first (stable list order). Empty
  /// list when not configured or nobody is signed in.
  Future<List<Goal>> loadAll() async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return const [];
    final cached = await loadCached();
    if (client == null) return cached;
    try {
      final rows = await client
          .from(_table)
          .select()
          .eq('user_id', uid)
          .order('created_at', ascending: true)
          .timeout(_timeout);
      final merged = await SyncQueue.instance.mergePendingRows(
        _table,
        uid,
        rows.cast<Map<String, dynamic>>(),
      );
      await OfflineCache.replaceRows(_table, uid, merged);
      return merged.map(_fromRow).toList();
    } catch (_) {
      return await loadCached();
    }
  }

  Future<List<Goal>> loadCached() async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await OfflineCache.readRows(_table, uid);
    return rows.map(_fromRow).toList();
  }

  Future<void> upsert(Goal g) async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    final row = _toRow(g, uid);
    await OfflineCache.upsertRow(_table, uid, row);
    if (client == null) {
      SyncQueue.instance.enqueueUpsert(_table, row);
      return;
    }
    try {
      await client.from(_table).upsert(row).timeout(_timeout);
      await OfflineCache.upsertRow(_table, uid, row);
    } catch (_) {
      SyncQueue.instance.enqueueUpsert(_table, row);
    }
  }

  Future<void> delete(String id) async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    await OfflineCache.deleteRow(_table, uid, id);
    if (client == null) {
      SyncQueue.instance.enqueueDelete(_table, id, userId: uid);
      return;
    }
    try {
      await client
          .from(_table)
          .delete()
          .eq('id', id)
          .eq('user_id', uid)
          .timeout(_timeout);
      await OfflineCache.deleteRow(_table, uid, id);
    } catch (_) {
      SyncQueue.instance.enqueueDelete(_table, id, userId: uid);
    }
  }

  Map<String, dynamic> _toRow(Goal g, String? uid) => {
    'id': g.id,
    if (uid != null) 'user_id': uid,
    'name': g.name,
    'icon_codepoint': g.icon.codePoint,
    'target_amount': g.targetAmount,
    'saved_amount': g.savedAmount,
    'monthly_saving': g.monthlySaving,
    'saving_frequency': g.savingFrequency,
    'target_date': g.targetDate.toUtc().toIso8601String(),
  };

  Goal _fromRow(Map<String, dynamic> row) => Goal(
    id: row['id'] as String,
    name: row['name'] as String,
    icon: _iconFromCodePoint((row['icon_codepoint'] as num).toInt()),
    targetAmount: (row['target_amount'] as num).toDouble(),
    savedAmount: (row['saved_amount'] as num).toDouble(),
    monthlySaving: (row['monthly_saving'] as num).toDouble(),
    savingFrequency: row['saving_frequency'] as String? ?? 'monthly',
    targetDate: DateTime.parse(row['target_date'] as String).toLocal(),
  );

  // Constant icon lookup keeps Flutter's icon tree-shaker intact.
  static IconData _iconFromCodePoint(int codePoint) {
    for (final icon in _knownIcons) {
      if (icon.codePoint == codePoint) return icon;
    }
    return Icons.savings_rounded;
  }

  static const _knownIcons = <IconData>[
    Icons.laptop_mac_rounded,
    Icons.flight_takeoff_rounded,
    Icons.health_and_safety_rounded,
    Icons.smartphone_rounded,
    Icons.savings_rounded,
    Icons.school_rounded,
    Icons.directions_car_rounded,
    Icons.home_rounded,
    Icons.flag_rounded,
  ];
}
