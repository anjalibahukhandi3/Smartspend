import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/offline_cache.dart';
import '../../core/services/supabase_service.dart';
import '../../core/services/sync_queue.dart';
import '../../models/user_profile.dart';

/// Mirrors the user profile to the single-row Supabase `profiles` table
/// (row id `profile`). No-op (and never throws) when Supabase is not
/// configured.
class ProfileRepository {
  static const _table = 'profiles';
  static const _kRowId = 'profile';
  static const _timeout = Duration(seconds: 8);

  SupabaseClient? get _client => SupabaseService.instance.client;

  /// The signed-in user's id (null until someone logs in). Every user
  /// gets their own profile row (same `id`, different `user_id`) — the
  /// per-user RLS policies in supabase/schema.sql enforce it.
  String? get _uid => _client?.auth.currentUser?.id;

  /// Returns the stored profile, or null when not configured / not
  /// signed in / no row yet.
  Future<UserProfile?> load() async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return null;
    final cached = await loadCached();
    if (client == null) return cached;
    try {
      final rows = await client
          .from(_table)
          .select()
          .eq('id', _kRowId)
          .eq('user_id', uid)
          .limit(1)
          .timeout(_timeout);
      final merged = await SyncQueue.instance.mergePendingRows(
        _table,
        uid,
        rows.cast<Map<String, dynamic>>(),
      );
      await OfflineCache.replaceRows(_table, uid, merged);
      if (merged.isEmpty) return null;
      return _fromRow(merged.first);
    } catch (_) {
      return await loadCached();
    }
  }

  Future<UserProfile?> loadCached() async {
    final uid = _uid;
    if (uid == null) return null;
    final rows = await OfflineCache.readRows(_table, uid);
    if (rows.isEmpty) return null;
    return _fromRow(rows.first);
  }

  UserProfile _fromRow(Map<String, dynamic> row) => UserProfile(
    fullName: row['full_name'] as String? ?? '',
    email: row['email'] as String? ?? '',
    phone: row['phone'] as String? ?? '',
    memberTier: row['member_tier'] as String? ?? 'Smart Saver',
    joinDate: row['join_date'] as String? ?? '',
    monthlyIncome: (row['monthly_income'] as num? ?? 0).toDouble(),
    occupation: row['occupation'] as String? ?? '',
    streakDays: (row['streak_days'] as num? ?? 0).toInt(),
    healthScore: (row['health_score'] as num? ?? 0).toInt(),
    biometricsEnabled: row['biometrics_enabled'] as bool? ?? false,
    appLockEnabled: row['app_lock_enabled'] as bool? ?? false,
    avatarUrl: row['avatar_url'] as String? ?? '',
  );

  Future<void> save(UserProfile u) async {
    final client = _client;
    final uid = _uid;
    if (uid == null) return;
    final row = _toRow(u, uid);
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

  Map<String, dynamic> _toRow(UserProfile u, String? uid) => {
    'id': _kRowId,
    if (uid != null) 'user_id': uid,
    'full_name': u.fullName,
    'email': u.email,
    'phone': u.phone,
    'member_tier': u.memberTier,
    'join_date': u.joinDate,
    'monthly_income': u.monthlyIncome,
    'occupation': u.occupation,
    'streak_days': u.streakDays,
    'health_score': u.healthScore,
    'biometrics_enabled': u.biometricsEnabled,
    'app_lock_enabled': u.appLockEnabled,
    'avatar_url': u.avatarUrl,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
  };
}
