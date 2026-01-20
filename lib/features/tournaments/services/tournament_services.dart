import 'package:football_prediction/core/storage/cache_store.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class TournamentsService {
  final SupabaseClient supabase;
  const TournamentsService(this.supabase);

  static String _cacheKey(String tab) => 'tournaments_cache_$tab';

  Future<List<Map<String, dynamic>>> fetchTournaments({
    required String tab, 
  }) async {
    try {
      final now = DateTime.now().toUtc().toIso8601String();

      var query = supabase.from('tournament').select('*');

      if (tab == 'upcoming') {
        query = query.filter('start_date', 'gt', now);
      } else if (tab == 'ongoing') {
        query = query.filter('start_date', 'lte', now).filter('end_date', 'gte', now);
      } else if (tab == 'past') {
        query = query.filter('end_date', 'lt', now);
      }

      final data = await query;
      final items = List<Map<String, dynamic>>.from(data);

      await CacheStore.writeJson(_cacheKey(tab), {
        'items': items,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return items;
    } catch (_) {
      final cached = CacheStore.readJson(_cacheKey(tab));
      if (cached != null) {
        return List<Map<String, dynamic>>.from(cached['items'] ?? const []);
      }
      rethrow;
    }
  }
}