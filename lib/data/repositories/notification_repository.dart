import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/offline_cache.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/sync_queue.dart';
import '../../models/app_notification.dart';

/// Mirrors notifications (and their read state) to the Supabase
/// `notifications` table. IconData and Color are stored as their
/// numeric codepoint / value. No-op (and never throws) when Supabase
/// is not configured.
class NotificationRepository {
  static const _table = 'notifications';
  static const _timeout = Duration(seconds: 8);

  SupabaseClient? get _client => SupabaseService.instance.client;

  /// The signed-in user's id (null until someone logs in). Every row is
  /// tagged with it and every query filters by it — the per-user RLS
  /// policies in supabase/schema.sql enforce the same rule server-side.
  String? get _uid => _client?.auth.currentUser?.id;

  /// Loads all notifications, newest first. Empty list when not
  /// configured or nobody is signed in.
  Future<List<AppNotification>> loadAll() async {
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
          .order('created_at', ascending: false)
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

  Future<List<AppNotification>> loadCached() async {
    final uid = _uid;
    if (uid == null) return const [];
    final rows = await OfflineCache.readRows(_table, uid);
    return rows.map(_fromRow).toList();
  }

  Future<void> upsert(AppNotification n) async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    final row = _toRow(n, uid);
    row['created_at'] = DateTime.now().toUtc().toIso8601String();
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

  /// Marks one notification read by id.
  Future<void> markRead(String id) async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    await OfflineCache.updateRow(_table, uid, id, {'is_read': true});
    if (client == null) {
      SyncQueue.instance.enqueueUpdate(_table, id, {
        'is_read': true,
      }, userId: uid);
      return;
    }
    try {
      await client
          .from(_table)
          .update({'is_read': true})
          .eq('id', id)
          .eq('user_id', uid)
          .timeout(_timeout);
      await OfflineCache.updateRow(_table, uid, id, {'is_read': true});
    } catch (_) {
      SyncQueue.instance.enqueueUpdate(_table, id, {
        'is_read': true,
      }, userId: uid);
    }
  }

  /// Marks every stored notification read in one statement.
  Future<void> markAllRead() async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    await OfflineCache.updateRowsWhere(_table, uid, 'is_read', false, {
      'is_read': true,
    });
    if (client == null) {
      SyncQueue.instance.enqueueUpdateWhere(_table, 'is_read', false, {
        'is_read': true,
      }, userId: uid);
      return;
    }
    try {
      await client
          .from(_table)
          .update({'is_read': true})
          .eq('is_read', false)
          .eq('user_id', uid)
          .timeout(_timeout);
      await OfflineCache.updateRowsWhere(_table, uid, 'is_read', false, {
        'is_read': true,
      });
    } catch (_) {
      SyncQueue.instance.enqueueUpdateWhere(_table, 'is_read', false, {
        'is_read': true,
      }, userId: uid);
    }
  }

  Map<String, dynamic> _toRow(AppNotification n, String? uid) => {
    'id': n.id,
    if (uid != null) 'user_id': uid,
    'type': n.type.name,
    'title': n.title,
    'body': n.body,
    'time_ago': n.timeAgo,
    'icon_codepoint': n.icon.codePoint,
    'color_value': n.color.toARGB32(),
    'is_read': n.isRead,
  };

  AppNotification _fromRow(Map<String, dynamic> row) => AppNotification(
    id: row['id'] as String,
    type: NotificationType.values.firstWhere(
      (t) => t.name == row['type'],
      orElse: () => NotificationType.alert,
    ),
    title: row['title'] as String,
    body: row['body'] as String? ?? '',
    timeAgo: row['time_ago'] as String? ?? '',
    icon: _iconFromCodePoint((row['icon_codepoint'] as num).toInt()),
    color: Color((row['color_value'] as num).toInt()),
    isRead: row['is_read'] as bool? ?? false,
  );

  // Constant icon lookup keeps Flutter's icon tree-shaker intact.
  static IconData _iconFromCodePoint(int codePoint) {
    for (final icon in _knownIcons) {
      if (icon.codePoint == codePoint) return icon;
    }
    return Icons.notifications_rounded;
  }

  static const _knownIcons = <IconData>[
    Icons.error_outline_rounded,
    Icons.warning_amber_rounded,
    Icons.pie_chart_outline_rounded,
    Icons.savings_rounded,
    Icons.emoji_events_rounded,
    Icons.trending_up_rounded,
    Icons.notifications_rounded,
  ];
}
