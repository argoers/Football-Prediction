import 'package:flutter/material.dart';
import '../../../core/constants/app_colors.dart';

class LeaderboardHeader extends StatelessWidget {
  final String groupName;
  final String tournamentName;
  final String creatorName;
  final bool isCreator;
  final bool isFinished;
  final bool inviting;
  final VoidCallback onInvite;
  final VoidCallback onBack;

  const LeaderboardHeader({
    super.key,
    required this.groupName,
    required this.tournamentName,
    required this.creatorName,
    required this.isCreator,
    required this.isFinished,
    required this.inviting,
    required this.onInvite,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final showCreator = creatorName.trim().isNotEmpty;
    final canInvite = isCreator && !isFinished;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 72, 12, 12),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomLeft,
          colors: [AppColors.blueDark, AppColors.blueLight],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back, color: Colors.white),
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 80),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  groupName,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  tournamentName,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white),
                ),
              ],
            ),
          ),

          if (canInvite)
            Positioned(
              left: 48,
              child: IconButton(
                tooltip: 'Invite',
                onPressed: inviting ? null : onInvite,
                icon: inviting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(Icons.person_add_alt_1, color: Colors.white),
              ),
            ),

          if (showCreator)
            Positioned(
              right: 12,
              bottom: 10,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Creator:',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    creatorName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
