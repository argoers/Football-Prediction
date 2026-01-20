import 'package:supabase_flutter/supabase_flutter.dart';

class MatchListData {
  final List<Map<String, dynamic>> matches;
  final Map<int, String> teamNameById;
  final Map<int, Prediction> myPredictionByMatchId;

  MatchListData({
    required this.matches,
    required this.teamNameById,
    required this.myPredictionByMatchId,
  });
}

class Prediction {
  final int matchId;
  final int home;
  final int away;

  Prediction({required this.matchId, required this.home, required this.away});
}

class MatchLoader {
  MatchLoader(this.supabase);
  final SupabaseClient supabase;

  Future<MatchListData> loadTournament(int tournamentId) async {
    final matchesRaw = await supabase
        .from('match')
        .select(
          'id, start_time, game_finished, home_team_id, away_team_id, '
          'home_team_score, away_team_score, tournament_id',
        )
        .eq('tournament_id', tournamentId)
        .order('start_time');

    return _buildData(List<Map<String, dynamic>>.from(matchesRaw));
  }

  Future<MatchListData> loadUpcoming({int limit = 10}) async {
    final nowIso = DateTime.now().toUtc().toIso8601String();

    final matchesRaw = await supabase
        .from('match')
        .select(
          'id, start_time, game_finished, home_team_id, away_team_id, '
          'home_team_score, away_team_score, tournament_id',
        )
        .eq('game_finished', false)
        .gte('start_time', nowIso)
        .order('start_time')
        .limit(limit);

    return _buildData(List<Map<String, dynamic>>.from(matchesRaw));
  }

  Future<MatchListData> _buildData(List<Map<String, dynamic>> matches) async {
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

    // Teams
    Map<int, String> teamNameById = {};
    if (teamIds.isNotEmpty) {
      final teamsRaw = await supabase
          .from('team')
          .select('id, name')
          .inFilter('id', teamIds.toList());

      final teams = List<Map<String, dynamic>>.from(teamsRaw);
      teamNameById = {
        for (final t in teams) (t['id'] as num).toInt(): (t['name'] as String),
      };
    }

    // Predictions (current user only)
    final authUser = supabase.auth.currentUser;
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

    return MatchListData(
      matches: matches,
      teamNameById: teamNameById,
      myPredictionByMatchId: myPredictionByMatchId,
    );
  }
}