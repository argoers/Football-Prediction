part of '../screens/leaderboard.dart';

mixin _InvitePeopleDialog
    on _LeaderboardViewScreenStateBase, _LeaderboardServices {
  Future<void> _openInviteDialog() async {
    if (_inviting) return;

    final authUser = supabase.auth.currentUser;
    if (authUser == null) return;

    final emailsCtrl = TextEditingController();

    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (ctx) {
          bool saving = false;
          String? errorText;

          Future<void> submit(StateSetter setDialogState) async {
            final raw = emailsCtrl.text.trim();
            final emails = raw
                .split(',')
                .map((e) => e.trim().toLowerCase())
                .where((e) => e.isNotEmpty)
                .toList();

            if (emails.isEmpty) {
              setDialogState(() => errorText = 'Please enter at least one email');
              return;
            }

            final invalid = emails.where((e) => !e.contains('@')).toList();
            if (invalid.isNotEmpty) {
              setDialogState(() => errorText = 'Invalid email: ${invalid.first}');
              return;
            }

            final uniqueEmails = emails.toSet().toList();
            final myEmail = (authUser.email ?? '').trim().toLowerCase();
            if (myEmail.isNotEmpty && uniqueEmails.contains(myEmail)) {
              setDialogState(() => errorText = "You can't invite yourself.");
              return;
            }

            try {
              setDialogState(() {
                saving = true;
                errorText = null;
              });

              if (mounted) setState(() => _inviting = true);

              final existingRaw = await supabase
                  .from('group_invite')
                  .select('email,status')
                  .eq('group_id', widget.groupId)
                  .inFilter('email', uniqueEmails);

              final existing = List<Map<String, dynamic>>.from(existingRaw);

              final statusByEmail = <String, String>{};
              for (final r in existing) {
                final email = (r['email'] ?? '').toString().toLowerCase().trim();
                final status = (r['status'] ?? '').toString().toLowerCase().trim();
                if (email.isNotEmpty) statusByEmail[email] = status;
              }

              final allowed = <String>[];
              final blocked = <String>[];

              for (final e in uniqueEmails) {
                final status = statusByEmail[e];
                if (status == null || status == 'declined') {
                  allowed.add(e);
                } else {
                  blocked.add(e);
                }
              }

              if (blocked.isNotEmpty) {
                setDialogState(() {
                  saving = false;
                  errorText =
                      'Already invited: ${blocked.first}';
                });
                return;
              }

              await _insertGroupInvites(
                emails: allowed,
                invitedByUserId: authUser.id,
              );

              if (!mounted) return;

              if (Navigator.of(ctx).canPop()) Navigator.of(ctx).pop();

              final msg = 'Invite(s) sent: ${allowed.length}';

              showSnackBar(context, msg);
            } catch (e) {
              setDialogState(() {
                saving = false;
                errorText = 'Failed to invite: $e';
              });
            } finally {
              if (mounted) setState(() => _inviting = false);
            }
          }

          return StatefulBuilder(
            builder: (ctx, setDialogState) {
              return AlertDialog(
                backgroundColor: AppColors.background,
                title: const Text(
                  'Invite people',
                  style: TextStyle(
                    color: AppColors.blueDark,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                content: TextField(
                  controller: emailsCtrl,
                  autocorrect: false,
                  enableSuggestions: false,
                  enabled: !saving,
                  minLines: 1,
                  maxLines: 6,
                  decoration: InputDecoration(
                    labelText: 'Emails (comma separated)',
                    hintText: 'ago@mail.ee, eve@mail.ee',
                    filled: true,
                    fillColor: Colors.white,
                    errorText: errorText,
                    focusedBorder: const OutlineInputBorder(
                      borderSide: BorderSide(color: AppColors.blueDark, width: 2),
                    ),
                    border: const OutlineInputBorder(),
                  ),
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                ),
                actions: [
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.blueDark,
                    ),
                    onPressed: saving ? null : () => Navigator.of(ctx).pop(),
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.blueDark,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: saving ? null : () => submit(setDialogState),
                    child: saving
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Send'),
                  ),
                ],
              );
            },
          );
        },
      );
    } finally {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        emailsCtrl.dispose();
      });
    }
  }
}