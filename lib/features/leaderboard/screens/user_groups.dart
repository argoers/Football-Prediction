import 'dart:async';

import 'package:flutter/material.dart';
import 'package:football_prediction/shared/utils/snackbar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:football_prediction/core/storage/cache_store.dart';

import 'leaderboard.dart';
import '../../../shared/widgets/states.dart';
import '../../../shared/widgets/tab_pills.dart';
import '../../../core/constants/app_colors.dart';
import '../models/create_group_payload.dart';

part '../dialogs/leaderboard_dialogs.dart';
part '../services/user_groups.dart';
part '../widgets/group_card.dart';

class UserGroupsScreen extends StatefulWidget {
  const UserGroupsScreen({super.key});

  @override
  State<UserGroupsScreen> createState() => _UserGroupsScreenState();
}

abstract class _UserGroupsScreenStateBase extends State<UserGroupsScreen> {
  final supabase = Supabase.instance.client;

  String _tab = 'active';
  late Future<List<Map<String, dynamic>>> _future;

  bool _creating = false;

  bool _hasPendingInvites = false;
}

class _UserGroupsScreenState extends _UserGroupsScreenStateBase
    with _UserGroupsServices, _LeaderboardDialogs {
  @override
  void initState() {
    super.initState();
    _future = _fetchGroups();
  }

  void _setTab(String tab) {
    if (_tab == tab) return;
    setState(() {
      _tab = tab;
      _future = _fetchGroups();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        titleSpacing: 32,
        title: const Text(
          'Your Groups',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.blueDark,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Invites',
            onPressed: _openPendingInvitesDialog,
            icon: Stack(
              clipBehavior: Clip.none,
              children: [
                const Padding(
                  padding: EdgeInsets.only(right: 8),
                  child: Icon(
                    Icons.mail_outline,
                    size: 28,
                    color: AppColors.blueDark,
                  ),
                ),
                if (_hasPendingInvites)
                  Positioned(
                    right: 7,
                    top: -1,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.accentOrange,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 32),
            child: Image.asset(
              'assets/images/logo.png',
              width: 40,
              height: 40,
              fit: BoxFit.contain,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.accentPeach,
        foregroundColor: AppColors.accentOrange,
        onPressed: _creating ? null : _openCreateGroupDialog,
        icon: _creating
            ? const SizedBox(
                height: 18,
                width: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.group_add),
        label: Text(_creating ? 'Creating...' : 'Create group'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            TabPills(
              value: _tab,
              onChanged: _setTab,
              labels: const [('active', 'Active'), ('finished', 'Finished')],
            ),
            const SizedBox(height: 16),
            Expanded(
              child: FutureBuilder<List<Map<String, dynamic>>>(
                future: _future,
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snap.hasError) {
                    return ErrorState(
                      message: 'Failed to load groups.\n${snap.error}',
                      onRetry: () => setState(() => _future = _fetchGroups()),
                    );
                  }

                  final items = snap.data ?? [];
                  if (items.isEmpty) {
                    return const EmptyState(
                      title: 'No leaderboards',
                      subtitle:
                          'Create a group or join one to see leaderboards.',
                    );
                  }

                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final g = items[i];

                      final groupId = (g['id'] as num).toInt();
                      final groupName = (g['name'] ?? '').toString();

                      final t = g['tournament'] as Map<String, dynamic>?;
                      final tournamentName = (t?['name'] ?? '').toString();

                      return GroupCard(
                        title: groupName,
                        subtitle: tournamentName,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => LeaderboardScreen(
                                groupId: groupId,
                                groupName: groupName,
                                tournamentName: tournamentName,
                              ),
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
