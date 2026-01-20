part of '../screens/leaderboard.dart';

mixin _LeaderboardServices on _LeaderboardViewScreenStateBase {
  String _cacheKeyLoad(String userId) => 'leaderboard_${widget.groupId}_$userId';

  Future<LeaderboardData> _load() async {
    final authUser = supabase.auth.currentUser;
    if (authUser == null) throw Exception('Not logged in');

    final key = _cacheKeyLoad(authUser.id);

    try {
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
          userId: (r['user_id'] ?? '').toString(),
          name: name.isNotEmpty ? name : (r['user_id'] ?? '').toString(),
          predictions: (r['predictions'] as num?)?.toInt() ?? 0,
          points: (r['points'] as num?)?.toInt() ?? 0,
        );
      }).toList();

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

      String? creatorName;
      for (final r in rows) {
        if (r.userId == createdBy) {
          creatorName = r.name;
          break;
        }
      }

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
        }
      }

      final isCreator = authUser.id == createdBy;

      bool isFinished = false;
      final t = group['tournament'] as Map<String, dynamic>?;
      final endDate = (t?['end_date'] ?? '').toString(); 
      if (endDate.isNotEmpty) {
        final today = DateTime.now().toUtc();
        final todayStr =
            '${today.year.toString().padLeft(4, '0')}-'
            '${today.month.toString().padLeft(2, '0')}-'
            '${today.day.toString().padLeft(2, '0')}';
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
        'activeUserId': result.activeUserId,
        'creatorUserId': result.creatorUserId,
        'creatorName': result.creatorName,
        'isCreator': result.isCreator,
        'isFinished': result.isFinished,
        'rows': result.rows
            .map(
              (r) => {
                'userId': r.userId,
                'name': r.name,
                'predictions': r.predictions,
                'points': r.points,
              },
            )
            .toList(),
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return result;
    } catch (e) {
      final cached = CacheStore.readJson(key);
      if (cached != null) {
        final rowsRaw = List<Map<String, dynamic>>.from(cached['rows'] ?? const []);

        final rows = rowsRaw.map((m) {
          return LeaderboardRow(
            userId: (m['userId'] ?? '').toString(),
            name: (m['name'] ?? '').toString(),
            predictions: (m['predictions'] as num?)?.toInt() ?? 0,
            points: (m['points'] as num?)?.toInt() ?? 0,
          );
        }).toList();

        return LeaderboardData(
          rows: rows,
          creatorUserId: (cached['creatorUserId'] ?? '').toString(),
          creatorName: (cached['creatorName'] ?? '').toString(),
          isCreator: (cached['isCreator'] as bool?) ?? false,
          isFinished: (cached['isFinished'] as bool?) ?? false,
          activeUserId: (cached['activeUserId'] ?? authUser.id).toString(),
        );
      }

      rethrow;
    }
  }

  Future<void> _insertGroupInvites({
    required List<String> emails,
    required String invitedByUserId,
  }) async {
    await supabase.from('group_invite').upsert(
      emails
          .map(
            (email) => {
              'group_id': widget.groupId,
              'email': email,
              'invited_by': invitedByUserId,
              'status': 'pending',
              'responded_at': null,
              'created_at': DateTime.now().toUtc().toIso8601String(),
            },
          )
          .toList(),
      onConflict: 'group_id,email',
    );
  }
}