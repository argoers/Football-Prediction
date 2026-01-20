part of '../screens/leaderboard.dart';

// NOTE: This part file assumes the parent `leaderboard.dart` library imports CacheStore:
// import 'package:football_prediction/core/storage/cache_store.dart';

// Pure refactor: backend/data methods moved out of the main file.
// Offline: caches last successful payload per (groupId,userId).

extension _LeaderboardServices on _LeaderboardScreenState {
  static String _cacheKey({required int groupId, required String userId}) =>
      'leaderboard_${groupId}_$userId';

  Future<LeaderboardData> _loadLeaderboard() async {
    final authUser = supabase.auth.currentUser;
    if (authUser == null) throw Exception('Not logged in');

    final key = _cacheKey(groupId: widget.groupId, userId: authUser.id);

    try {
      // 1) leaderboard rows
      final raw = await supabase
          .from('group_leaderboard')
          .select('group_id, user_id, username, full_name, points, predictions')
          .eq('group_id', widget.groupId)
          .order('points', ascending: false)
          .order('predictions', ascending: false);

      final data = List<Map<String, dynamic>>.from(raw);

      final rows = data.map((r) {
        final username = (r['username'] ?? '').toString();
        final fullName = (r['full_name'] ?? '').toString();
        final name = username.isNotEmpty ? username : fullName;

        return LeaderboardRow(
          userId: (r['user_id'] ?? '').toString(), // uuid
          name: name.isNotEmpty ? name : (r['user_id'] ?? '').toString(),
          predictions: (r['predictions'] as num?)?.toInt() ?? 0,
          points: (r['points'] as num?)?.toInt() ?? 0,
        );
      }).toList();

      // 2) group creator (+ tournament dates so we can detect finished)
      final group = await supabase
          .from('group')
          .select('''
            id,
            created_by_user_id,
            tournament:tournament_id ( id, start_date, end_date )
          ''')
          .eq('id', widget.groupId)
          .single();

      final createdBy = (group['created_by_user_id'] ?? '').toString();

      // 3) show creator name (best-effort)
      String? creatorName;
      for (final r in rows) {
        if (r.userId == createdBy) {
          creatorName = r.name;
          break;
        }
      }

      // fallback lookup from view (best effort)
      if (creatorName == null || creatorName.isEmpty) {
        try {
          final creatorRow = await supabase
              .from('group_leaderboard')
              .select('user_id, username, full_name')
              .eq('group_id', widget.groupId)
              .eq('user_id', createdBy)
              .maybeSingle();

          if (creatorRow != null) {
            final username = (creatorRow['username'] ?? '').toString();
            final fullName = (creatorRow['full_name'] ?? '').toString();
            final name = username.isNotEmpty ? username : fullName;
            if (name.isNotEmpty) creatorName = name;
          }
        } catch (_) {
          // ignore
        }
      }

      final isCreator = authUser.id == createdBy;

      // 4) finished: tournament end_date < today (UTC)
      bool isFinished = false;
      final t = group['tournament'] as Map<String, dynamic>?;
      final endDate = (t?['end_date'] ?? '').toString(); // expect YYYY-MM-DD
      if (endDate.isNotEmpty) {
        final today = DateTime.now().toUtc();
        final todayStr =
            '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
        isFinished = endDate.compareTo(todayStr) < 0;
      }

      final result = LeaderboardData(
        rows: rows,
        creatorUserId: createdBy,
        creatorName: creatorName ?? '',
        isCreator: isCreator,
        isFinished: isFinished,
        activeUserId: authUser.id,
      );

      await CacheStore.writeJson(key, {
        'creatorUserId': result.creatorUserId,
        'creatorName': result.creatorName,
        'isCreator': result.isCreator,
        'isFinished': result.isFinished,
        'activeUserId': result.activeUserId,
        'rows': result.rows
            .map((r) => {
                  'userId': r.userId,
                  'name': r.name,
                  'predictions': r.predictions,
                  'points': r.points,
                })
            .toList(),
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return result;
    } catch (e) {
      final cached = CacheStore.readJson(key);
      if (cached != null) {
        final rowsRaw = List<Map<String, dynamic>>.from(
          cached['rows'] ?? const [],
        );

        final rows = rowsRaw.map((r) {
          return LeaderboardRow(
            userId: (r['userId'] ?? '').toString(),
            name: (r['name'] ?? '').toString(),
            predictions: (r['predictions'] as num?)?.toInt() ?? 0,
            points: (r['points'] as num?)?.toInt() ?? 0,
          );
        }).toList();

        return LeaderboardData(
          rows: rows,
          creatorUserId: (cached['creatorUserId'] ?? '').toString(),
          creatorName: (cached['creatorName'] ?? '').toString(),
          isCreator: (cached['isCreator'] as bool?) ?? false,
          isFinished: (cached['isFinished'] as bool?) ?? false,
          activeUserId: (cached['activeUserId'] ?? '').toString(),
        );
      }

      rethrow;
    }
  }

  Future<void> _insertGroupInvites({
    required List<String> emails,
    required String invitedByUserId,
  }) async {
    await supabase.from('group_invite').insert(
      emails
          .map(
            (email) => {
              'group_id': widget.groupId,
              'email': email,
              'invited_by': invitedByUserId,
              'status': 'pending',
              'created_at': DateTime.now().toUtc().toIso8601String(),
            },
          )
          .toList(),
    );
  }
}
