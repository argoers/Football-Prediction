part of '../screens/matches.dart';

extension _PredictionDialog on _MatchesScreenState {
  Future<Prediction?> _openPredictDialog({
    required int matchId,
    required String homeTeam,
    required String awayTeam,
    required bool finished,
    required DateTime? startTime,
    Prediction? existing,
  }) async {
    if (_isPredictionClosed(finished: finished, startTime: startTime)) {
      showSnackBar(context, 'Predictions are closed for this match');
      return null;
    }

    final homeCtrl =
        TextEditingController(text: existing?.home.toString() ?? '');
    final awayCtrl =
        TextEditingController(text: existing?.away.toString() ?? '');

    String? homeError;
    String? awayError;

    final saved = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: AppColors.background,
              title: Text(
                '$homeTeam vs $awayTeam',
                style: const TextStyle(
                  color: AppColors.blueDark,
                  fontWeight: FontWeight.w800,
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: homeCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: InputDecoration(
                      labelText: '$homeTeam score',
                      errorText: homeError,
                      filled: true,
                      fillColor: Colors.white,
                      focusedBorder: const OutlineInputBorder(
                        borderSide:
                            BorderSide(color: AppColors.blueDark, width: 2),
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: awayCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    decoration: InputDecoration(
                      labelText: '$awayTeam score',
                      errorText: awayError,
                      filled: true,
                      fillColor: Colors.white,
                      focusedBorder: const OutlineInputBorder(
                        borderSide:
                            BorderSide(color: AppColors.blueDark, width: 2),
                      ),
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.blueDark,
                  ),
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blueDark,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () {
                    setDialogState(() {
                      homeError = null;
                      awayError = null;

                      final home = int.tryParse(homeCtrl.text.trim());
                      final away = int.tryParse(awayCtrl.text.trim());

                      if (home == null) {
                        homeError = 'Enter a valid number';
                      }
                      if (away == null) {
                        awayError = 'Enter a valid number';
                      }

                      if (homeError == null && awayError == null) {
                        Navigator.pop(ctx, true);
                      }
                    });
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    if (saved != true) return null;

    final home = int.parse(homeCtrl.text);
    final away = int.parse(awayCtrl.text);

    final authUser = supabase.auth.currentUser;
    if (authUser == null) return null;

    try {
      await _savePredictionToBackend(
        matchId: matchId,
        userId: authUser.id,
        home: home,
        away: away,
      );

      if (!mounted) return null;
      showSnackBar(context, 'Prediction saved');

      return Prediction(matchId: matchId, home: home, away: away);
    } catch (e) {
      if (!mounted) return null;
      showSnackBar(context, 'Failed to save prediction: $e');
      return null;
    }
  }
}
