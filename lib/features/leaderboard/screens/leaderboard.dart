import 'package:flutter/material.dart';
import 'package:football_prediction/shared/utils/snackbar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:football_prediction/core/storage/cache_store.dart';

import '../../../shared/widgets/states.dart';
import '../../../core/constants/app_colors.dart';
import '../widgets/leaderboard_header.dart';
import '../widgets/leaderboard_table.dart';
import '../models/leaderboard_data.dart';
import '../models/leaderboard_row.dart';

part '../dialogs/invite_people.dart';
part '../services/leaderboard.dart';

class LeaderboardScreen extends StatefulWidget {
  final int groupId;
  final String groupName;
  final String tournamentName;

  const LeaderboardScreen({
    super.key,
    required this.groupId,
    required this.groupName,
    required this.tournamentName,
  });

  @override
  State<LeaderboardScreen> createState() => _LeaderboardScreenState();
}

abstract class _LeaderboardViewScreenStateBase
    extends State<LeaderboardScreen> {
  final supabase = Supabase.instance.client;

  late Future<LeaderboardData> _future;
  bool _inviting = false;
}

class _LeaderboardScreenState extends _LeaderboardViewScreenStateBase
    with _LeaderboardServices, _InvitePeopleDialog {
  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: FutureBuilder<LeaderboardData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorState(
              message: 'Failed to load leaderboard.\n${snap.error}',
              onRetry: () => setState(() => _future = _load()),
            );
          }

          final data = snap.data!;
          final rows = data.rows;

          return Column(
            children: [
              LeaderboardHeader(
                groupName: widget.groupName,
                tournamentName: widget.tournamentName,
                creatorName: data.creatorName,
                isCreator: data.isCreator,
                isFinished: data.isFinished,
                inviting: _inviting,
                onInvite: _openInviteDialog,
                onBack: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: LeaderboardTable(
                      rows: rows,
                      activeUserId: data.activeUserId, 
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
