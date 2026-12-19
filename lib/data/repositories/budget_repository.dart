import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/offline_cache.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/sync_queue.dart';

/// Mirrors the monthly budget to the single-row Supabase `budgets` table.
/// No-op (and never throws) when Supabase is not configured.
class BudgetRepository {
  static const _table = 'budgets';
  static const _timeout = Duration(seconds: 8);

  SupabaseClient? get _client => SupabaseService.instance.client;

  /// The signed-in user's id (null until someone logs in). Every user
  /// gets their own budget row (same `id`, different `user_id`) — the
  /// per-user RLS policies in supabase/schema.sql enforce it.
  String? get _uid => _client?.auth.currentUser?.id;

  /// Returns the stored monthly limit, or null when not configured /
  /// not signed in / no row exists yet (the provider then keeps its
  /// sample value).
  Future<double?> loadMonthlyLimit() async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return null;
    final cached = await loadCachedMonthlyLimit();
    if (client == null) return cached;
    try {
      final rows = await client
          .from(_table)
          .select()
          .eq('id', 1)
          .eq('user_id', uid)
          .limit(1)
          .timeout(_timeout);
      final merged = await SyncQueue.instance.mergePendingRows(
        _table,
        uid,
        rows.cast<Map<String, dynamic>>(),
      );
      await OfflineCache.replaceRows(_table, uid, merged);
      if (merged.isEmpty) return 0;
      return (merged.first['monthly_limit'] as num).toDouble();
    } catch (_) {
      return await loadCachedMonthlyLimit();
    }
  }

  Future<double?> loadCachedMonthlyLimit() async {
    final uid = _uid;
    if (uid == null) return null;
    final rows = await OfflineCache.readRows(_table, uid);
    if (rows.isEmpty) return null;
    return (rows.first['monthly_limit'] as num).toDouble();
  }

  Future<void> saveMonthlyLimit(double limit) async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    final row = _toRow(limit, uid);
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

  Map<String, dynamic> _toRow(double limit, String? uid) => {
    'id': 1,
    if (uid != null) 'user_id': uid,
    'monthly_limit': limit,
  };
}
