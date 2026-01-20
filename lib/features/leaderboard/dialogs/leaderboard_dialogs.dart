part of '../screens/user_groups.dart';

mixin _LeaderboardDialogs on _UserGroupsScreenStateBase, _UserGroupsServices {
  Future<void> _openPendingInvitesDialog() async {
    final user = supabase.auth.currentUser;
    final email = user?.email?.toLowerCase();
    if (user == null || email == null || email.isEmpty) {
      showSnackBar(context, 'Please log in with an email account');
      return;
    }

    try {
      final invites = await _fetchPendingInvites(email);

      if (!mounted) return;

      await showDialog<void>(
        context: context,
        builder: (ctx) {
          return AlertDialog(
            backgroundColor: AppColors.background,

            title: const Text(
              'Invites',
              style: TextStyle(
                color: AppColors.blueDark,
                fontWeight: FontWeight.w900,
              ),
            ),

            content: SizedBox(
              width: double.maxFinite,
              child: invites.isEmpty
                  ? const Text(
                      'No pending invites.',
                      style: TextStyle(color: AppColors.blueDark),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      itemCount: invites.length,
                      separatorBuilder: (_, _) =>
                          Divider(height: 16, color: Colors.grey.shade400),
                      itemBuilder: (_, i) {
                        final inv = invites[i];
                        final inviteId = (inv['id'] as num).toInt();
                        final groupId = (inv['group_id'] as num).toInt();

                        final group = inv['group'] as Map<String, dynamic>?;
                        final groupName = (group?['name'] ?? 'Group')
                            .toString();

                        final tournament =
                            group?['tournament'] as Map<String, dynamic>?;
                        final tournamentName = (tournament?['name'] ?? '')
                            .toString();

                        return Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.black12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                groupName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.blueDark,
                                ),
                              ),
                              if (tournamentName.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  tournamentName,
                                  style: TextStyle(color: Colors.grey.shade700),
                                ),
                              ],
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: AppColors.blueDark,
                                        side: const BorderSide(
                                          color: AppColors.blueDark,
                                        ),
                                      ),
                                      onPressed: () async {
                                        Navigator.pop(ctx);
                                        await _declineInvite(inviteId);
                                        await _refreshPendingInvitesBadge(
                                          email,
                                        );
                                      },
                                      child: const Text(
                                        'Decline',
                                        style: TextStyle(fontSize: 11),
                                      ),
                                    ),
                                  ),
                                  Expanded(
                                    child: ElevatedButton(
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(
                                          0xFF1A447A,
                                        ),
                                        foregroundColor: Colors.white,
                                      ),
                                      onPressed: () async {
                                        Navigator.pop(ctx);
                                        await _acceptInvite(inviteId, groupId);
                                        await _refreshPendingInvitesBadge(
                                          email,
                                        );
                                      },
                                      child: const Text(
                                        'Accept',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),

            actions: [
              TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.blueDark,
                ),
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Close'),
              ),
            ],
          );
        },
      );

      await _refreshPendingInvitesBadge(email);
    } catch (e) {
      if (!mounted) return;
      showSnackBar(context, 'Failed to load invites: $e');
    }
  }

  Future<void> _openCreateGroupDialog() async {
    if (_creating) return;

    final authUser = supabase.auth.currentUser;
    if (authUser == null) {
      showSnackBar(context, 'Please log in first');
      return;
    }
    final tournaments = await _fetchAvailableTournamentsForGroupCreate();
    if (!mounted) return;

    if (tournaments.isEmpty) {
      showSnackBar(context, 'No tournaments found');
      return;
    }

    final nameCtrl = TextEditingController();
    final emailsCtrl = TextEditingController();

    int selectedTournamentId = (tournaments.first['id'] as num).toInt();

    try {
      final payload = await showDialog<CreateGroupPayload?>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
  String? nameError;

  return StatefulBuilder(
    builder: (dialogContext, setDialogState) {
      return AlertDialog(
        backgroundColor: AppColors.background,
        title: const Text(
          'Create group',
          style: TextStyle(
            color: AppColors.blueDark,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: selectedTournamentId,
                decoration: const InputDecoration(
                  labelText: 'Tournament',
                  floatingLabelBehavior: FloatingLabelBehavior.always,
                  filled: true,
                  fillColor: Colors.white,
                  focusedBorder: OutlineInputBorder(
                    borderSide: BorderSide(color: AppColors.blueDark, width: 2),
                  ),
                  border: OutlineInputBorder(),
                ),
                items: tournaments.map((t) {
                  final id = (t['id'] as num).toInt();
                  final name = (t['name'] ?? '').toString();
                  return DropdownMenuItem(value: id, child: Text(name));
                }).toList(),
                onChanged: (v) {
                  if (v == null) return;
                  setDialogState(() => selectedTournamentId = v);
                },
              ),
              const SizedBox(height: 12),

              TextField(
                controller: nameCtrl,
                decoration: InputDecoration(
                  labelText: 'Group name',
                  hintText: 'e.g. My Friends',
                  filled: true,
                  fillColor: Colors.white,
                  errorText: nameError,
                  focusedBorder: const OutlineInputBorder(
                    borderSide: BorderSide(color: AppColors.blueDark, width: 2),
                  ),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (nameError != null) {
                    setDialogState(() => nameError = null);
                  }
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.blueDark),
            onPressed: () {
              FocusManager.instance.primaryFocus?.unfocus();
              Future.microtask(() {
                if (Navigator.of(dialogContext).canPop()) {
                  Navigator.of(dialogContext).pop(null);
                }
              });
            },
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.blueDark,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              final groupName = nameCtrl.text.trim();

              if (groupName.isEmpty) {
                setDialogState(() => nameError = 'Please enter a group name');
                return;
              }

              if (groupName.length > 30) {
                setDialogState(() => nameError = 'Max 30 characters');
                return;
              }

              FocusManager.instance.primaryFocus?.unfocus();

              final result = CreateGroupPayload(
                tournamentId: selectedTournamentId,
                groupName: groupName,
                rawEmails: emailsCtrl.text,
              );

              Future.microtask(() {
                if (Navigator.of(dialogContext).canPop()) {
                  Navigator.of(dialogContext).pop(result);
                }
              });
            },
            child: const Text('Create'),
          ),
        ],
      );
    },
  );
},
      );

      if (payload == null) return;

      setState(() => _creating = true);

      final invitedCount = await _createGroupAndInvites(
        payload,
        authUserId: authUser.id,
      );

      if (!mounted) return;

      setState(() {
        _future = _fetchGroups();
      });

      final email = supabase.auth.currentUser?.email?.toLowerCase();
      if (email != null && email.isNotEmpty) {
        await _refreshPendingInvitesBadge(email);
      }
      if (!mounted) return;
      showSnackBar(
        context,
        invitedCount == 0
            ? 'Group created'
            : 'Group created. $invitedCount invite(s) added.',
      );
    } catch (e) {
      if (!mounted) return;
      showSnackBar(context, 'Failed to create group: $e');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }
}
