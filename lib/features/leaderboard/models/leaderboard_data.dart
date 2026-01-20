import 'leaderboard_row.dart';

class LeaderboardData {
  final List<LeaderboardRow> rows;
  final String creatorUserId;
  final String creatorName; 
  final bool isCreator;
  final bool isFinished;
  final String activeUserId;

  LeaderboardData({
    required this.rows,
    required this.creatorUserId,
    required this.creatorName,
    required this.isCreator,
    required this.isFinished,
    required this.activeUserId,
  });
}