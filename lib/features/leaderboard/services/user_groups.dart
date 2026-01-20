part of '../screens/user_groups.dart';

mixin _UserGroupsServices on _UserGroupsScreenStateBase {
  String _groupsCacheKey(String userId) => 'user_groups_$userId';
  String _pendingBadgeCacheKey(String email) => 'pending_invites_badge_${email.toLowerCase()}';
  String _pendingInvitesCacheKey(String email) => 'pending_invites_list_${email.toLowerCase()}';
  String _tournamentsCacheKey() => 'tournaments_available_for_group_create';

  String _todayStrUtc() {
    final today = DateTime.now().toUtc();
    return '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
  }

  bool _isFinished(Map<String, dynamic> g, String todayStr) {
    final t = g['tournament'] as Map<String, dynamic>?;
    if (t == null) return false;

    final end = (t['end_date'] ?? '').toString();
    if (end.isEmpty) return false;

    return end.compareTo(todayStr) < 0;
  }

  List<Map<String, dynamic>> _applyTabFilter(
    List<Map<String, dynamic>> groups,
    String todayStr,
  ) {
    return groups.where((g) {
      if (_tab == 'finished') return _isFinished(g, todayStr);
      return !_isFinished(g, todayStr);
    }).toList();
  }

  Future<List<Map<String, dynamic>>> _fetchGroups() async {
    final authUser = supabase.auth.currentUser;
    if (authUser == null) throw Exception('Not logged in');

    final todayStr = _todayStrUtc();
    final key = _groupsCacheKey(authUser.id);

    try {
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
      final groups = rows
          .map((r) => r['group'] as Map<String, dynamic>)
          .toList();

      await CacheStore.writeJson(key, {
        'groups': groups,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return _applyTabFilter(groups, todayStr);
    } catch (e) {
      final cached = CacheStore.readJson(key);
      if (cached != null) {
        final groups = List<Map<String, dynamic>>.from(
          cached['groups'] ?? const [],
        );
        return _applyTabFilter(groups, todayStr);
      }
      rethrow;
    }
  }

  Future<void> _refreshPendingInvitesBadge(String email) async {
    final key = _pendingBadgeCacheKey(email);

    try {
      final raw = await supabase
          .from('group_invite')
          .select('id')
          .eq('status', 'pending')
          .ilike('email', email)
          .limit(1);

      final has = (raw as List).isNotEmpty;

      await CacheStore.writeJson(key, {
        'hasPendingInvites': has,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      if (!mounted) return;
      setState(() => _hasPendingInvites = has);
    } catch (_) {
      final cached = CacheStore.readJson(key);
      final has = cached?['hasPendingInvites'] == true;

      if (!mounted) return;
      setState(() => _hasPendingInvites = has);
    }
  }

  Future<void> _acceptInvite(int inviteId, int groupId) async {
    final user = supabase.auth.currentUser;
    if (user == null) return;

    try {
      await supabase.from('group_member').upsert({
        'group_id': groupId,
        'user_id': user.id,
      }, onConflict: 'group_id,user_id');

      await supabase
          .from('group_invite')
          .update({
            'status': 'accepted',
            'responded_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', inviteId);

      if (!mounted) return;
      showSnackBar(context, 'Invite accepted');

      setState(() {
        _future = _fetchGroups();
      });

      final email = user.email?.toLowerCase();
      if (email != null && email.isNotEmpty) {
        await _refreshPendingInvitesBadge(email);
      }
    } catch (e) {
      if (!mounted) return;
      showSnackBar(context, 'Failed to accept invite: $e');
    }
  }

  Future<void> _declineInvite(int inviteId) async {
    try {
      await supabase
          .from('group_invite')
          .update({
            'status': 'declined',
            'responded_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', inviteId);

      if (!mounted) return;
      showSnackBar(context, 'Invite declined');

      final email = supabase.auth.currentUser?.email?.toLowerCase();
      if (email != null && email.isNotEmpty) {
        await _refreshPendingInvitesBadge(email);
      }
    } catch (e) {
      if (!mounted) return;
      showSnackBar(context, 'Failed to decline invite: $e');
    }
  }

  Future<List<Map<String, dynamic>>> _fetchPendingInvites(String email) async {
    final key = _pendingInvitesCacheKey(email);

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

      final list = List<Map<String, dynamic>>.from(raw);

      await CacheStore.writeJson(key, {
        'invites': list,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return list;
    } catch (e) {
      final cached = CacheStore.readJson(key);
      if (cached != null) {
        return List<Map<String, dynamic>>.from(
          cached['invites'] ?? const [],
        );
      }
      rethrow;
    }
  }

  
  Future<List<Map<String, dynamic>>> _fetchAvailableTournamentsForGroupCreate() async {
    final todayStr = _todayStrUtc();
    final key = _tournamentsCacheKey();

    try {
      final raw = await supabase
          .from('tournament')
          .select('id, name, start_date, end_date')
          .order('start_date', ascending: false);

      final tournaments = List<Map<String, dynamic>>.from(raw);

      final filtered = tournaments.where((t) {
        final end = (t['end_date'] ?? '').toString();
        if (end.isEmpty) return true;
        return end.compareTo(todayStr) >= 0;
      }).toList();

      await CacheStore.writeJson(key, {
        'tournaments': filtered,
        'cachedAt': DateTime.now().toUtc().toIso8601String(),
      });

      return filtered;
    } catch (e) {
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
        .split(RegExp(r'[\n,; ]+'))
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
            .map(
              (email) => {
                'group_id': groupId,
                'email': email,
                'invited_by': authUserId,
                'status': 'pending',
                'created_at': DateTime.now().toUtc().toIso8601String(),
              },
            )
            .toList(),
      );
    }

    return emails.length;
  }
}
