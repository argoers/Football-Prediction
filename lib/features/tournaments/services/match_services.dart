part of '../screens/matches.dart';

extension _MatchesServices on _MatchesScreenState {
  String _matchesCacheKey(int tournamentId, String? userId) =>
      'matches_tournament_${tournamentId}_user_${userId ?? "anon"}';

  Future<MatchData> _load() async {
    final authUser = supabase.auth.currentUser;
    final cacheKey = _matchesCacheKey(widget.tournamentId, authUser?.id);

    try {
      final matchesRaw = await supabase
          .from('match')
          .select(
            'id, start_time, game_finished, home_team_id, away_team_id, '
            'home_team_score, away_team_score',
          )
          .eq('tournament_id', widget.tournamentId)
          .order('start_time', ascending: true);

      final matches = List<Map<String, dynamic>>.from(matchesRaw);

      final matchIds = <int>[];
      final teamIds = <int>{};

      for (final m in matches) {
        final id = (m['id'] as num?)?.toInt();
        if (id != null) matchIds.add(id);

        final h = m['home_team_id'];
        final a = m['away_team_id'];
        if (h != null) teamIds.add((h as num).toInt());
        if (a != null) teamIds.add((a as num).toInt());
      }

      final Map<int, String> teamNameById = {};
      final Map<int, String> teamCodeById = {};

      if (teamIds.isNotEmpty) {
        final teamsRaw = await supabase
            .from('team')
            .select('id, name, country_code')
            .inFilter('id', teamIds.toList());

        final teams = List<Map<String, dynamic>>.from(teamsRaw);

        for (final t in teams) {
          final id = (t['id'] as num).toInt();
          teamNameById[id] = (t['name'] ?? '').toString();
          teamCodeById[id] =
              (t['country_code'] ?? '').toString().toUpperCase();
        }
      }

      final Map<int, Prediction> myPredictionByMatchId = {};

      if (authUser != null && matchIds.isNotEmpty) {
        final predsRaw = await supabase
            .from('prediction')
            .select('match_id, home_score, away_score')
            .eq('user_id', authUser.id)
            .inFilter('match_id', matchIds);

        final preds = List<Map<String, dynamic>>.from(predsRaw);

        for (final p in preds) {
          final mid = (p['match_id'] as num?)?.toInt();
          if (mid == null) continue;

          myPredictionByMatchId[mid] = Prediction(
            matchId: mid,
            home: (p['home_score'] as num?)?.toInt() ?? 0,
            away: (p['away_score'] as num?)?.toInt() ?? 0,
          );
        }
      }

      final data = MatchData(
        matches: matches,
        teamNameById: teamNameById,
        teamCodeById: teamCodeById,
        myPredictionByMatchId: myPredictionByMatchId,
      );

      _cache = data;

      await CacheStore.writeJson(cacheKey, {
        'matches': data.matches,
        'teamNameById': data.teamNameById.map((k, v) => MapEntry('$k', v)),
        'teamCodeById': data.teamCodeById.map((k, v) => MapEntry('$k', v)),
        'myPredictionByMatchId': data.myPredictionByMatchId.map(
          (k, v) => MapEntry('$k', {'home': v.home, 'away': v.away}),
        ),
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return data;
    } catch (e) {
      final cached = CacheStore.readJson(cacheKey);
      if (cached != null) {
        final matches = List<Map<String, dynamic>>.from(
          cached['matches'] ?? const [],
        );

        final rawNameMap = Map<String, dynamic>.from(
          cached['teamNameById'] ?? const {},
        );
        final rawCodeMap = Map<String, dynamic>.from(
          cached['teamCodeById'] ?? const {},
        );

        final teamNameById = <int, String>{};
        rawNameMap.forEach((k, v) {
          final id = int.tryParse(k);
          if (id != null) teamNameById[id] = v.toString();
        });

        final teamCodeById = <int, String>{};
        rawCodeMap.forEach((k, v) {
          final id = int.tryParse(k);
          if (id != null) teamCodeById[id] = v.toString();
        });

        final rawPreds = Map<String, dynamic>.from(
          cached['myPredictionByMatchId'] ?? const {},
        );
        final myPredictionByMatchId = <int, Prediction>{};

        rawPreds.forEach((k, v) {
          final mid = int.tryParse(k);
          if (mid == null) return;
          final map = v is Map ? Map<String, dynamic>.from(v) : null;
          if (map == null) return;

          myPredictionByMatchId[mid] = Prediction(
            matchId: mid,
            home: (map['home'] as num?)?.toInt() ?? 0,
            away: (map['away'] as num?)?.toInt() ?? 0,
          );
        });

        final data = MatchData(
          matches: matches,
          teamNameById: teamNameById,
          teamCodeById: teamCodeById,
          myPredictionByMatchId: myPredictionByMatchId,
        );

        _cache = data;
        return data;
      }

      rethrow;
    }
  }

  Future<void> _savePredictionToBackend({
    required int matchId,
    required String userId,
    required int home,
    required int away,
  }) async {
    await supabase.from('prediction').upsert({
      'match_id': matchId,
      'user_id': userId,
      'home_score': home,
      'away_score': away,
    }, onConflict: 'user_id,match_id');

    final current = _cache;
    if (current == null) return;

    final nextPreds = Map<int, Prediction>.from(current.myPredictionByMatchId);
    nextPreds[matchId] = Prediction(matchId: matchId, home: home, away: away);

    final next = MatchData(
      matches: current.matches,
      teamNameById: current.teamNameById,
      teamCodeById: current.teamCodeById,
      myPredictionByMatchId: nextPreds,
    );

    _cache = next;

    final cacheKey = _matchesCacheKey(widget.tournamentId, userId);
    await CacheStore.writeJson(cacheKey, {
      'matches': next.matches,
      'teamNameById': next.teamNameById.map((k, v) => MapEntry('$k', v)),
      'teamCodeById': next.teamCodeById.map((k, v) => MapEntry('$k', v)),
      'myPredictionByMatchId': next.myPredictionByMatchId.map(
        (k, v) => MapEntry('$k', {'home': v.home, 'away': v.away}),
      ),
      'cachedAt': DateTime.now().toUtc().toIso8601String(),
    });
  }
}
