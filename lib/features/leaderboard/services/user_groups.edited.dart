part of '../screens/user_groups.dart';

// NOTE: This part file assumes the parent `user_groups.dart` library imports CacheStore:
// import 'package:football_prediction/core/storage/cache_store.dart';

mixin _UserGroupsServices on _UserGroupsScreenStateBase {
  static String _groupsCacheKey({required String userId, required String tab}) =>
      'user_groups_${userId}_$tab';

  static String _pendingInvitesCacheKey({required String email}) =>
      'pending_invites_badge_${email.toLowerCase()}';

  Future<List<Map<String, dynamic>>> _fetchGroups() async {
    final authUser = supabase.auth.currentUser;
    if (authUser == null) throw Exception('Not logged in');

    final cacheKey = _groupsCacheKey(userId: authUser.id, tab: _tab);

    try {
      final today = DateTime.now().toUtc();
      final todayStr =
          '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

      final raw = await supabase
          .from('group_member')
          .select('''
            group:group_id (
              id,
              name,
              tournament_id,
              tournament:tournament_id ( id, name, start_date, end_date )
            )
          ''')
          .eq('user_id', authUser.id);

      final rows = List<Map<String, dynamic>>.from(raw);
      final groups =
          rows.map((r) => r['group'] as Map<String, dynamic>).toList();

      bool isFinished(Map<String, dynamic> g) {
        final t = g['tournament'] as Map<String, dynamic>?;
        if (t == null) return false;

        final end = (t['end_date'] ?? '').toString();
        if (end.isEmpty) return false; // treat missing end_date as active

        return end.compareTo(todayStr) < 0;
      }

      final filtered = groups.where((g) {
        if (_tab == 'finished') return isFinished(g);
        return !isFinished(g); // active = not finished (includes upcoming + running)
      }).toList();

      await CacheStore.writeJson(cacheKey, {
        'groups': filtered,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return filtered;
    } catch (e) {
      final cached = CacheStore.readJson(cacheKey);
      if (cached != null) {
        final groups = List<Map<String, dynamic>>.from(
          cached['groups'] ?? const [],
        );
        return groups;
      }
      rethrow;
    }
  }

  Future<void> _startPendingInvitesWatcher() async {
    final user = supabase.auth.currentUser;
    final email = user?.email?.toLowerCase();

    if (user == null || email == null || email.isEmpty) {
      if (mounted) setState(() => _hasPendingInvites = false);
      return;
    }

    await _refreshPendingInvitesBadge(email);

    _invitesChannel?.unsubscribe();
    _invitesChannel = supabase.channel('pending-invites-$email');

    _invitesChannel!
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'group_invite',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'email',
            value: email,
          ),
          callback: (_) async {
            await _refreshPendingInvitesBadge(email);
          },
        )
        .subscribe();
  }

  Future<void> _refreshPendingInvitesBadge(String email) async {
    final cacheKey = _pendingInvitesCacheKey(email: email);

    try {
      final raw = await supabase
          .from('group_invite')
          .select('id')
          .eq('status', 'pending')
          .ilike('email', email)
          .limit(1);

      final has = (raw as List).isNotEmpty;

      await CacheStore.writeJson(cacheKey, {
        'has': has,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      if (!mounted) return;
      setState(() => _hasPendingInvites = has);
    } catch (_) {
      // fallback to cached badge
      final cached = CacheStore.readJson(cacheKey);
      final has = (cached?['has'] as bool?) ?? false;

      if (!mounted) return;
      setState(() => _hasPendingInvites = has);
    }
  }

  Future<List<Map<String, dynamic>>> _fetchPendingInvites(String email) async {
    final key = 'pending_invites_${email.toLowerCase()}';

    try {
      final raw = await supabase
          .from('group_invite')
          .select('''
              id,
              group_id,
              email,
              status,
              created_at,
              group:group_id (
                id,
                name,
                tournament:tournament_id ( name )
              )
            ''')
          .eq('status', 'pending')
          .ilike('email', email)
          .order('created_at', ascending: false);

      final invites = List<Map<String, dynamic>>.from(raw);

      await CacheStore.writeJson(key, {
        'invites': invites,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return invites;
    } catch (_) {
      final cached = CacheStore.readJson(key);
      if (cached != null) {
        return List<Map<String, dynamic>>.from(cached['invites'] ?? const []);
      }
      rethrow;
    }
  }

  Future<List<Map<String, dynamic>>> _fetchAvailableTournamentsForGroupCreate() async {
    const key = 'available_tournaments_for_group_create';

    try {
      final today = DateTime.now().toUtc();
      final todayStr =
          '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';

      final raw = await supabase
          .from('tournament')
          .select('id, name, start_date, end_date')
          .order('start_date', ascending: false);

      final tournaments = List<Map<String, dynamic>>.from(raw);

      final available = tournaments.where((t) {
        final end = (t['end_date'] ?? '').toString();
        if (end.isEmpty) return true;
        return end.compareTo(todayStr) >= 0;
      }).toList();

      await CacheStore.writeJson(key, {
        'tournaments': available,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return available;
    } catch (_) {
      final cached = CacheStore.readJson(key);
      if (cached != null) {
        return List<Map<String, dynamic>>.from(
          cached['tournaments'] ?? const [],
        );
      }
      rethrow;
    }
  }

  Future<int> _createGroupAndInvites(
    CreateGroupPayload payload, {
    required String authUserId,
  }) async {
    final emails = payload.rawEmails
        .split(',')
        .map((e) => e.trim().toLowerCase())
        .where((e) => e.isNotEmpty && e.contains('@'))
        .toSet()
        .toList();

    final created = await supabase
        .from('group')
        .insert({
          'name': payload.groupName,
          'tournament_id': payload.tournamentId,
          'created_by_user_id': authUserId,
        })
        .select('id')
        .single();

    final groupIdAny = created['id'];
    if (groupIdAny == null) {
      throw Exception('Group insert did not return id. created=$created');
    }
    final groupId = (groupIdAny as num).toInt();

    await supabase.from('group_member').insert({
      'group_id': groupId,
      'user_id': authUserId,
    });

    if (emails.isNotEmpty) {
      await supabase.from('group_invite').insert(
        emails
            .map((email) => {
                  'group_id': groupId,
                  'email': email,
                  'invited_by': authUserId,
                  'status': 'pending',
                  'created_at': DateTime.now().toUtc().toIso8601String(),
                })
            .toList(),
      );
    }

    return emails.length;
  }

  Future<void> _acceptInvite(int inviteId, int groupId) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    await supabase.from('group_member').upsert(
      {
        'group_id': groupId,
        'user_id': user.id,
      },
      onConflict: 'group_id,user_id',
    );

    await supabase.from('group_invite').update({
      'status': 'accepted',
      'responded_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', inviteId);
  }

  Future<void> _declineInvite(int inviteId) async {
    await supabase.from('group_invite').update({
      'status': 'declined',
      'responded_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', inviteId);
  }
}
