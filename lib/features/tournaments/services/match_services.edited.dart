part of '../screens/matches.dart';

// NOTE: This part file assumes the parent `matches.dart` library imports CacheStore:
// import 'package:football_prediction/core/storage/cache_store.dart';

extension _MatchesServices on _MatchesScreenState {
  static String _cacheKey({required int tournamentId, String? userId}) {
    final u = (userId == null || userId.isEmpty) ? 'anon' : userId;
    return 'matches_${tournamentId}_$u';
  }

  Future<TournamentDetailData> _load() async {
    final authUser = supabase.auth.currentUser;
    final key = _cacheKey(tournamentId: widget.tournamentId, userId: authUser?.id);

    try {
      final matchesRaw = await supabase
          .from('match')
          .select(
            'id, start_time, game_finished, home_team_id, away_team_id, '
            'home_team_score, away_team_score',
          )
          .eq('tournament_id', widget.tournamentId)
          .order('start_time');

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

      // ✅ names + country codes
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
          teamCodeById[id] = (t['country_code'] ?? '').toString().toUpperCase();
        }
      }

      final Map<int, Prediction> myPredictionByMatchId = {};

      if (authUser != null && matchIds.isNotEmpty) {
        final predsRaw = await supabase
            .from('prediction')
            .select('match_id, home_score, away_score')
            .eq('user_id', authUser.id) // uuid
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

      final data = TournamentDetailData(
        matches: matches,
        teamNameById: teamNameById,
        teamCodeById: teamCodeById,
        myPredictionByMatchId: myPredictionByMatchId,
      );

      _cache = data;

      await CacheStore.writeJson(key, {
        'matches': data.matches,
        'teamNameById': data.teamNameById.map((k, v) => MapEntry('$k', v)),
        'teamCodeById': data.teamCodeById.map((k, v) => MapEntry('$k', v)),
        'myPredictionByMatchId': data.myPredictionByMatchId.map(
          (k, v) => MapEntry('$k', {'matchId': v.matchId, 'home': v.home, 'away': v.away}),
        ),
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return data;
    } catch (e) {
      final cached = CacheStore.readJson(key);
      if (cached != null) {
        final matches = List<Map<String, dynamic>>.from(
          cached['matches'] ?? const [],
        );

        Map<int, String> parseStrMap(dynamic raw) {
          final m = Map<String, dynamic>.from(raw ?? const {});
          final out = <int, String>{};
          m.forEach((k, v) {
            final id = int.tryParse(k);
            if (id != null) out[id] = v.toString();
          });
          return out;
        }

        final teamNameById = parseStrMap(cached['teamNameById']);
        final teamCodeById = parseStrMap(cached['teamCodeById']);

        final predsRaw = Map<String, dynamic>.from(
          cached['myPredictionByMatchId'] ?? const {},
        );
        final myPredictionByMatchId = <int, Prediction>{};
        predsRaw.forEach((k, v) {
          final id = int.tryParse(k);
          if (id == null) return;
          final obj = v is Map ? Map<String, dynamic>.from(v) : const <String, dynamic>{};
          myPredictionByMatchId[id] = Prediction(
            matchId: (obj['matchId'] as num?)?.toInt() ?? id,
            home: (obj['home'] as num?)?.toInt() ?? 0,
            away: (obj['away'] as num?)?.toInt() ?? 0,
          );
        });

        final data = TournamentDetailData(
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
      'user_id': userId, // uuid
      'home_score': home,
      'away_score': away,
    }, onConflict: 'user_id,match_id');
  }
}
