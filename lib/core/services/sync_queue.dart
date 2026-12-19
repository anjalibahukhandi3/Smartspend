import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';

/// Offline safety net for cloud writes.
///
/// When a repository write cannot reach Supabase (backend down, device
/// offline, app started before the network is ready) the operation is
/// stored here as JSON in SharedPreferences and replayed — oldest first —
/// as soon as the backend answers again. The queue survives app restarts.
///
/// The queue is only active when Supabase credentials are configured:
/// in local demo mode there is no backend to sync to, so nothing is
/// ever queued.
///
/// Behaviour notes:
/// - A newer queued operation for the same table + target replaces the
///   older one, so replaying never applies stale payloads.
/// - Transient network failures are retried with backoff and never discard
///   the operation.
/// - Every operation is tied to its account so another signed-in user
///   cannot replay or remove it.
class SyncQueue {
  SyncQueue._() {
    Connectivity().onConnectivityChanged.listen(
      (results) {
        if (results.any((result) => result != ConnectivityResult.none)) {
          unawaited(drain());
        }
      },
      onError: (Object error) {
        debugPrint('Could not monitor network connectivity: $error');
      },
    );
  }

  static final SyncQueue instance = SyncQueue._();

  static const _prefsKey = 'spendsmart_sync_queue_v1';
  static const _requestTimeout = Duration(seconds: 8);
  static const _retryDelays = [
    Duration(seconds: 10),
    Duration(seconds: 20),
    Duration(seconds: 40),
    Duration(seconds: 80),
    Duration(seconds: 160),
    Duration(minutes: 5),
  ];

  final List<Map<String, dynamic>> _ops = <Map<String, dynamic>>[];
  bool _restored = false;
  bool _draining = false;
  Future<void>? _restoreFuture;
  Timer? _retryTimer;
  int _retryIndex = 0;

  /// Number of writes waiting to reach the cloud.
  int get pendingCount => _ops.length;

  /// True while a drain pass is replaying queued operations.
  bool get isDraining => _draining;

  /// The client once Supabase is initialized, null otherwise (including
  /// demo mode). Kept local so this file has no dependency on
  /// [SupabaseService] and no import cycle can appear.
  SupabaseClient? get _client {
    if (!SupabaseConfig.isConfigured) return null;
    try {
      return Supabase.instance.client;
    } catch (_) {
      return null; // Supabase.initialize() has not completed yet.
    }
  }

  // ---------- enqueue ----------

  /// Queues an upsert of [row] into [table]. Rows are matched by their
  /// `id` column; a table whose key is something else (such as
  /// `user_settings`) passes that value as [key] so two writes to the
  /// same row replace each other instead of piling up.
  void enqueueUpsert(String table, Map<String, dynamic> row, {String? key}) {
    _enqueue({
      'kind': 'upsert',
      'table': table,
      'row': row,
      'key': key ?? row['id'],
    });
  }

  /// Queues a delete of the row with [id] from [table].
  void enqueueDelete(String table, String id, {String? userId}) {
    _enqueue({
      'kind': 'delete',
      'table': table,
      'key': id,
      if (userId != null) 'user_id': userId,
    });
  }

  /// Queues a patch of the row with [id] inside [table].
  void enqueueUpdate(
    String table,
    String id,
    Map<String, dynamic> values, {
    String? userId,
  }) {
    _enqueue({
      'kind': 'update',
      'table': table,
      'values': values,
      'key': id,
      if (userId != null) 'user_id': userId,
    });
  }

  /// Queues a patch of every row where [column] == [value].
  void enqueueUpdateWhere(
    String table,
    String column,
    dynamic value,
    Map<String, dynamic> values, {
    String? userId,
  }) {
    _enqueue({
      'kind': 'update',
      'table': table,
      'values': values,
      'match_column': column,
      'match_value': value,
      // Not a row id — used only for de-duplication of this kind.
      'key': '$column=$value',
      if (userId != null) 'user_id': userId,
    });
  }

  void _enqueue(Map<String, dynamic> op) {
    if (!SupabaseConfig.isConfigured) return; // demo mode: nothing to queue
    unawaited(_enqueueAfterRestore(op));
  }

  Future<void> _enqueueAfterRestore(Map<String, dynamic> op) async {
    await _ensureRestored();
    // Newest payload wins: replace an older queued op with the same
    // table + kind + target instead of replaying both.
    final i = _ops.indexWhere(
      (o) =>
          o['table'] == op['table'] &&
          o['kind'] == op['kind'] &&
          o['key'] == op['key'] &&
          _owner(o) == _owner(op),
    );
    if (i >= 0) {
      _ops[i] = op;
    } else {
      _ops.add(op);
    }
    await _persist();
    // Try to flush immediately — this is instant when we are online and
    // a no-op when the backend is still unreachable.
    await drain();
  }

  // ---------- replay ----------

  /// Replays this user's queued operations. Network errors are retried
  /// with increasing delays; operations for other accounts are deferred.
  Future<void> drain() async {
    if (_draining) return;
    await _ensureRestored();
    final client = _client;
    if (client == null) return; // backend not reachable yet
    if (_ops.isEmpty) return;
    final uid = client.auth.currentUser?.id;
    if (uid == null) return;
    _draining = true;
    final tried = <Map<String, dynamic>>{};
    final initialCount = _ops.length;
    var transientFailure = false;
    while (tried.length < initialCount) {
      final index = _ops.indexWhere(
        (op) =>
            !tried.contains(op) && (_owner(op) == null || _owner(op) == uid),
      );
      if (index < 0) break;
      final op = _ops.removeAt(index);
      tried.add(op);
      try {
        await _run(client, op, uid);
        await _persist();
      } catch (error) {
        if (_isTransientFailure(error)) {
          _ops.insert(index.clamp(0, _ops.length), op);
          transientFailure = true;
          await _persist();
          break;
        }
        final attempts = ((op['attempts'] as num?) ?? 0).toInt() + 1;
        op['attempts'] = attempts;
        debugPrint(
          'Offline sync rejected ${op['table']} write (attempt $attempts): '
          '$error',
        );
        _ops.add(op);
        await _persist();
      }
    }
    _draining = false;
    final hasCurrentUserOps = _ops.any(
      (op) => _owner(op) == null || _owner(op) == uid,
    );
    if (transientFailure || hasCurrentUserOps) {
      _scheduleRetry();
    } else {
      _retryTimer?.cancel();
      _retryTimer = null;
      _retryIndex = 0;
    }
  }

  Future<void> _run(
    SupabaseClient client,
    Map<String, dynamic> op,
    String currentUid,
  ) async {
    final table = op['table'] as String;
    final kind = op['kind'] as String;
    if (kind == 'upsert') {
      final row = (op['row'] as Map).cast<String, dynamic>();
      await client
          .from(table)
          .upsert({...row, 'user_id': row['user_id'] ?? currentUid})
          .timeout(_requestTimeout);
    } else if (kind == 'update') {
      final values = (op['values'] as Map).cast<String, dynamic>();
      final matchColumn = op['match_column'] as String?;
      if (matchColumn == null) {
        await client
            .from(table)
            .update(values)
            .eq('id', op['key'])
            .eq('user_id', currentUid)
            .timeout(_requestTimeout);
      } else {
        await client
            .from(table)
            .update(values)
            .eq(matchColumn, op['match_value'])
            .eq('user_id', currentUid)
            .timeout(_requestTimeout);
      }
    } else if (kind == 'delete') {
      await client
          .from(table)
          .delete()
          .eq('id', op['key'])
          .eq('user_id', currentUid)
          .timeout(_requestTimeout);
    }
  }

  String? _owner(Map<String, dynamic> op) {
    final direct = op['user_id'];
    if (direct is String) return direct;
    final row = op['row'];
    if (row is Map && row['user_id'] is String) {
      return row['user_id'] as String;
    }
    return null;
  }

  bool _isTransientFailure(Object error) {
    final type = error.runtimeType.toString().toLowerCase();
    final message = error.toString().toLowerCase();
    return type.contains('socket') ||
        type.contains('clientexception') ||
        type.contains('timeout') ||
        message.contains('failed host lookup') ||
        message.contains('network is unreachable') ||
        message.contains('connection refused') ||
        message.contains('xmlhttprequest error') ||
        message.contains('failed to fetch');
  }

  void _scheduleRetry() {
    if (_retryTimer != null) return;
    final index = _retryIndex.clamp(0, _retryDelays.length - 1);
    final delay = _retryDelays[index];
    if (_retryIndex < _retryDelays.length - 1) _retryIndex++;
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      unawaited(drain());
    });
  }

  Future<List<Map<String, dynamic>>> mergePendingRows(
    String table,
    String userId,
    List<Map<String, dynamic>> remoteRows,
  ) async {
    await _ensureRestored();
    final rows = <String, Map<String, dynamic>>{
      for (final row in remoteRows)
        if (row['id'] != null) row['id'].toString(): row,
    };
    for (final op in _ops.where(
      (op) => op['table'] == table && _owner(op) == userId,
    )) {
      final kind = op['kind'];
      final id = op['key']?.toString();
      if (kind == 'upsert') {
        final row = (op['row'] as Map).cast<String, dynamic>();
        final rowId = row['id']?.toString() ?? row['key']?.toString();
        if (rowId != null) rows[rowId] = row;
      } else if (kind == 'delete' && id != null) {
        rows.remove(id);
      } else if (kind == 'update') {
        final values = (op['values'] as Map).cast<String, dynamic>();
        final matchColumn = op['match_column'] as String?;
        for (final entry in rows.entries.toList()) {
          final matches = matchColumn == null
              ? entry.key == id
              : entry.value[matchColumn] == op['match_value'];
          if (matches) rows[entry.key] = {...entry.value, ...values};
        }
      }
    }
    return rows.values.toList();
  }

  // ---------- persistence ----------

  Future<void> _persist() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, jsonEncode(_ops));
    } catch (error) {
      debugPrint('Could not persist offline sync queue: $error');
    }
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      _ops
        ..clear()
        ..addAll(decoded.whereType<Map<String, dynamic>>());
    } catch (error) {
      debugPrint('Could not restore offline sync queue: $error');
    } finally {
      _restored = true;
    }
  }

  Future<void> _ensureRestored() {
    if (_restored) return Future<void>.value();
    return _restoreFuture ??= _restore().whenComplete(() {
      _restoreFuture = null;
    });
  }
}
