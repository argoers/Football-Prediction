import 'prediction.dart';

class MatchData {
  final List<Map<String, dynamic>> matches;
  final Map<int, String> teamNameById;
  final Map<int, String> teamCodeById;
  final Map<int, Prediction> myPredictionByMatchId;

  MatchData({
    required this.matches,
    required this.teamNameById,
    required this.teamCodeById,
    required this.myPredictionByMatchId,
  });
}
