import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/offline_cache.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/sync_queue.dart';
import '../../models/ledger_entry.dart';

/// Mirrors the Lend & Borrow ledger to the Supabase `ledger_entries` table.
/// No-op (and never throws) when Supabase is not configured.
class LedgerRepository {
  static const _table = 'ledger_entries';
  static const _timeout = Duration(seconds: 8);

  SupabaseClient? get _client => SupabaseService.instance.client;

  /// The signed-in user's id (null until someone logs in). Every row is
  /// tagged with it and every query filters by it — the per-user RLS
  /// policies in supabase/schema.sql enforce the same rule server-side.
  String? get _uid => _client?.auth.currentUser?.id;

  /// Loads all entries, newest first. Empty list when not configured
  /// or nobody is signed in.
  Future<List<LedgerEntry>> loadAll() async {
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
          .order('date', ascending: false)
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

  Future<List<LedgerEntry>> loadCached() async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await OfflineCache.readRows(_table, uid);
    return rows.map(_fromRow).toList();
  }

  Future<void> upsert(LedgerEntry e) async {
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

  Map<String, dynamic> _toRow(LedgerEntry e, String? uid) => {
    'id': e.id,
    if (uid != null) 'user_id': uid,
    'person': e.person,
    'amount': e.amount,
    'note': e.note,
    'date': e.date.toUtc().toIso8601String(),
    'direction': e.direction.name,
    'settled': e.settled,
    'settled_date': e.settledDate?.toUtc().toIso8601String(),
  };

  LedgerEntry _fromRow(Map<String, dynamic> row) => LedgerEntry(
    id: row['id'] as String,
    person: row['person'] as String,
    amount: (row['amount'] as num).toDouble(),
    note: row['note'] as String? ?? '',
    date: DateTime.parse(row['date'] as String).toLocal(),
    direction: LedgerDirection.values.firstWhere(
      (d) => d.name == row['direction'],
      orElse: () => LedgerDirection.given,
    ),
    settled: row['settled'] as bool? ?? false,
    settledDate: row['settled_date'] == null
        ? null
        : DateTime.parse(row['settled_date'] as String).toLocal(),
  );
}
