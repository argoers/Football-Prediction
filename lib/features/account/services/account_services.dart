part of '../screens/account.dart';

class _AccountService {
  final SupabaseClient supabase;
  const _AccountService(this.supabase);

  String _userInfoKey(String userId) => 'account_user_info_$userId';
  String _statsKey(String userId) => 'account_stats_$userId';

  Future<AccountUserInfo> loadUserInfo(User user) async {
    final userId = user.id;
    final cacheKey = _userInfoKey(userId);

    try {
      final fullName = user.userMetadata?['full_name']?.toString().trim();
      final displayName =
          (fullName != null && fullName.isNotEmpty) ? fullName : 'User';

      final row = await supabase
          .from('user')
          .select('username')
          .eq('id', userId)
          .maybeSingle();

      final uname = row?['username']?.toString().trim();
      final username = (uname != null && uname.isNotEmpty) ? uname : '—';

      final info = AccountUserInfo(displayName: displayName, username: username);

      await CacheStore.writeJson(cacheKey, {
        'displayName': info.displayName,
        'username': info.username,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return info;
    } catch (_) {
      final cached = CacheStore.readJson(cacheKey);
      if (cached != null) {
        return AccountUserInfo(
          displayName: (cached['displayName'] ?? 'User').toString(),
          username: (cached['username'] ?? '—').toString(),
        );
      }

      final fullName = user.userMetadata?['full_name']?.toString().trim();
      final displayName =
          (fullName != null && fullName.isNotEmpty) ? fullName : 'User';
      return AccountUserInfo(displayName: displayName, username: '—');
    }
  }

  Future<AccountStats> loadStats(User? user) async {
    if (user == null) {
      return AccountStats(
        predictionsCount: 0,
        tournamentsCount: 0,
        groupsCount: 0,
        accuracyText: '—',
      );
    }

    final userId = user.id;
    final cacheKey = _statsKey(userId);

    try {
      final predsRes = await supabase
          .from('prediction')
          .select('id')
          .eq('user_id', userId);
      final predictionsCount = (predsRes as List).length;

      final gmRows = await supabase
          .from('group_member')
          .select('group_id, group:group_id ( tournament_id )')
          .eq('user_id', userId);

      final groupIds = <int>{};
      final tournamentIds = <int>{};

      for (final r in (gmRows as List)) {
        final gid = r['group_id'];
        if (gid != null) groupIds.add((gid as num).toInt());

        final g = r['group'];
        if (g is Map && g['tournament_id'] != null) {
          tournamentIds.add((g['tournament_id'] as num).toInt());
        }
      }

      final groupsCount = groupIds.length;
      final tournamentsCount = tournamentIds.length;

      final predRows = await supabase
          .from('prediction')
          .select(
            'home_score, away_score, match:match_id ( game_finished, home_team_score, away_team_score )',
          )
          .eq('user_id', userId);

      int finished = 0;
      int correctOutcome = 0;

      int outcome(int h, int a) => h == a ? 0 : (h > a ? 1 : -1);

      for (final row in (predRows as List)) {
        final predHome = (row['home_score'] as num?)?.toInt();
        final predAway = (row['away_score'] as num?)?.toInt();
        final match = row['match'];

        if (predHome == null || predAway == null) continue;
        if (match is! Map) continue;

        final gameFinished = (match['game_finished'] as bool?) ?? false;
        if (!gameFinished) continue;

        final actualHome = (match['home_team_score'] as num?)?.toInt();
        final actualAway = (match['away_team_score'] as num?)?.toInt();
        if (actualHome == null || actualAway == null) continue;

        finished++;
        if (outcome(predHome, predAway) == outcome(actualHome, actualAway)) {
          correctOutcome++;
        }
      }

      final accuracyText = finished == 0
          ? '—'
          : '${((correctOutcome / finished) * 100).toStringAsFixed(0)}% ($correctOutcome/$finished)';

      final stats = AccountStats(
        predictionsCount: predictionsCount,
        tournamentsCount: tournamentsCount,
        groupsCount: groupsCount,
        accuracyText: accuracyText,
      );

      await CacheStore.writeJson(cacheKey, {
        'predictionsCount': stats.predictionsCount,
        'tournamentsCount': stats.tournamentsCount,
        'groupsCount': stats.groupsCount,
        'accuracyText': stats.accuracyText,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return stats;
    } catch (_) {
      final cached = CacheStore.readJson(cacheKey);
      if (cached != null) {
        return AccountStats(
          predictionsCount: (cached['predictionsCount'] as num?)?.toInt() ?? 0,
          tournamentsCount: (cached['tournamentsCount'] as num?)?.toInt() ?? 0,
          groupsCount: (cached['groupsCount'] as num?)?.toInt() ?? 0,
          accuracyText: (cached['accuracyText'] ?? '—').toString(),
        );
      }

      return AccountStats(
        predictionsCount: 0,
        tournamentsCount: 0,
        groupsCount: 0,
        accuracyText: '—',
      );
    }
  }

  Future<void> updateUsername({
    required String userId,
    required String nextUsername,
  }) async {
    try {
      final exists = await supabase
          .from('user')
          .select('id')
          .eq('username', nextUsername)
          .neq('id', userId)
          .maybeSingle();

      if (exists != null) {
        throw Exception('Username already taken');
      }

      await supabase
          .from('user')
          .update({'username': nextUsername})
          .eq('id', userId);

      final cacheKey = _userInfoKey(userId);
      final cached = CacheStore.readJson(cacheKey);
      if (cached != null) {
        cached['username'] = nextUsername;
        cached['cachedAt'] = DateTime.now().toUtc().toIso8601String();
        await CacheStore.writeJson(cacheKey, cached);
      }
    } catch (e) {
      final msg = e.toString().toLowerCase();
      if (msg.contains('unique')) throw Exception('Username already taken');
      if (msg.contains('already taken')) rethrow;
      throw Exception('Failed to update username');
    }
  }
}
