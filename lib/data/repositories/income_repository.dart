import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/offline_cache.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/sync_queue.dart';
import '../../models/income_entry.dart';

/// Job income + one-off earnings loaded together from Supabase.
class IncomeSnapshot {
  final double jobIncome;
  final List<IncomeEntry> earnings;

  const IncomeSnapshot({required this.jobIncome, required this.earnings});
}

/// Mirrors income data to the Supabase `income_entries` table.
/// The job salary lives in one row of type 'job' (id `job-monthly`);
/// one-off earnings are normal rows of type 'other'.
/// No-op (and never throws) when Supabase is not configured.
class IncomeRepository {
  static const _table = 'income_entries';
  static const _kJobRowId = 'job-monthly';
  static const _timeout = Duration(seconds: 8);

  SupabaseClient? get _client => SupabaseService.instance.client;

  /// The signed-in user's id (null until someone logs in). Every row is
  /// tagged with it and every query filters by it — the per-user RLS
  /// policies in supabase/schema.sql enforce the same rule server-side.
  String? get _uid => _client?.auth.currentUser?.id;

  /// Returns null when not configured / not signed in / the table is
  /// empty — the provider then keeps its sample / prefs data.
  Future<IncomeSnapshot?> loadAll() async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return null;
    final cached = await loadCached();
    if (client == null) return cached;
    try {
      final rows = await client
          .from(_table)
          .select()
          .eq('user_id', uid)
          .order('date', ascending: false)
          .timeout(_timeout);
      final merged = await SyncQueue.instance.mergePendingRows(
        _table,
        uid,
        rows.cast<Map<String, dynamic>>(),
      );
      await OfflineCache.replaceRows(_table, uid, merged);
      return _snapshot(merged);
    } catch (_) {
      return await loadCached();
    }
  }

  Future<IncomeSnapshot> loadCached() async {
    final uid = _uid;
    if (uid == null) return const IncomeSnapshot(jobIncome: 0, earnings: []);
    final rows = await OfflineCache.readRows(_table, uid);
    return _snapshot(rows);
  }

  IncomeSnapshot _snapshot(List<Map<String, dynamic>> rows) {
    double job = 0;
    final earnings = <IncomeEntry>[];
    for (final row in rows) {
      final entry = _fromRow(row);
      if (entry.type == IncomeType.job) {
        job = entry.amount;
      } else {
        earnings.add(entry);
      }
    }
    return IncomeSnapshot(jobIncome: job, earnings: earnings);
  }

  Future<void> saveJobIncome(double value) async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    final row = _toJobRow(value, uid);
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

  Future<void> upsert(IncomeEntry e) async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    final row = _toRow(e, uid);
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
      if (id != _kJobRowId) {
        SyncQueue.instance.enqueueDelete(_table, id, userId: uid);
      }
      return;
    }
    if (id == _kJobRowId) return; // job row is managed via saveJobIncome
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

  Map<String, dynamic> _toJobRow(double value, String? uid) => {
    'id': _kJobRowId,
    if (uid != null) 'user_id': uid,
    'source': 'Job salary',
    'amount': value,
    'date': DateTime.now().toUtc().toIso8601String(),
    'type': 'job',
  };

  Map<String, dynamic> _toRow(IncomeEntry e, String? uid) => {
    'id': e.id,
    if (uid != null) 'user_id': uid,
    'source': e.source,
    'amount': e.amount,
    'date': e.date.toUtc().toIso8601String(),
    'type': e.type.name,
  };

  IncomeEntry _fromRow(Map<String, dynamic> row) => IncomeEntry(
    id: row['id'] as String,
    source: row['source'] as String,
    amount: (row['amount'] as num).toDouble(),
    date: DateTime.parse(row['date'] as String).toLocal(),
    type: IncomeType.values.firstWhere(
      (t) => t.name == row['type'],
      orElse: () => IncomeType.other,
    ),
  );
}
