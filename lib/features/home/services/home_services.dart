import 'package:football_prediction/core/storage/cache_store.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/home_data.dart';

class HomeService {
  final SupabaseClient supabase;

  const HomeService(this.supabase);
  static const _cacheKey = 'home_data_cache';

  Future<HomeData> loadHome() async {
    try {
      final user = supabase.auth.currentUser;
      if (user == null) {
        return HomeData(matches: [], teamCodeById: {});
      }

      final gm = await supabase
          .from('group_member')
          .select('group:group_id ( tournament_id )')
          .eq('user_id', user.id);

      final tournamentIds = <int>{};
      for (final row in (gm as List)) {
        final g = row['group'];
        if (g != null && g['tournament_id'] != null) {
          tournamentIds.add((g['tournament_id'] as num).toInt());
        }
      }

      if (tournamentIds.isEmpty) {
        return HomeData(matches: [], teamCodeById: {});
      }

      final matchesRaw = await supabase
          .from('match')
          .select(
            'id, start_time, home_team_id, away_team_id, tournament_id, '
            'tournament:tournament_id ( name )',
          )
          .inFilter('tournament_id', tournamentIds.toList())
          .eq('game_finished', false)
          .gt('start_time', DateTime.now().toUtc().toIso8601String())
          .order('start_time', ascending: true)
          .limit(4);

      final matches = List<Map<String, dynamic>>.from(matchesRaw);

      final teamIds = <int>{};
      for (final m in matches) {
        final h = m['home_team_id'];
        final a = m['away_team_id'];
        if (h != null) teamIds.add((h as num).toInt());
        if (a != null) teamIds.add((a as num).toInt());
      }

      final Map<int, String> teamCodeById = {};

      if (teamIds.isNotEmpty) {
        final teamsRaw = await supabase
            .from('team')
            .select('id, country_code')
            .inFilter('id', teamIds.toList());

        final teams = List<Map<String, dynamic>>.from(teamsRaw);

        for (final t in teams) {
          final id = (t['id'] as num).toInt();
          teamCodeById[id] = (t['country_code'] ?? '').toString().toUpperCase();
        }
      }

      final data = HomeData(matches: matches, teamCodeById: teamCodeById);

      await CacheStore.writeJson(_cacheKey, {
        'matches': data.matches,
        'teamCodeById': data.teamCodeById.map((k, v) => MapEntry('$k', v)),
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return data;
    } catch (e) {
      final cached = CacheStore.readJson(_cacheKey);
      if (cached != null) {
        final matches = List<Map<String, dynamic>>.from(
          cached['matches'] ?? const [],
        );

        final rawMap = Map<String, dynamic>.from(
          cached['teamCodeById'] ?? const {},
        );

        final teamCodeById = <int, String>{};
        rawMap.forEach((k, v) {
          final id = int.tryParse(k);
          if (id != null) teamCodeById[id] = v.toString();
        });

        return HomeData(matches: matches, teamCodeById: teamCodeById);
      }

      rethrow;
    }
  }
}
