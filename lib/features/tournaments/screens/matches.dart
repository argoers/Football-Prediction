import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:football_prediction/shared/utils/snackbar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth/error_codes.dart' as auth_error;
import 'package:football_prediction/core/storage/cache_store.dart';

import '../../../shared/widgets/states.dart';
import '../../../core/constants/app_colors.dart';
import '../models/match_data.dart';
import '../models/prediction.dart';
import '../widgets/match_card.dart';

part '../dialogs/prediction_dialog.dart';
part '../services/match_services.dart';

class MatchesScreen extends StatefulWidget {
  final int tournamentId;
  final String? tournamentName;

  const MatchesScreen({
    super.key,
    required this.tournamentId,
    this.tournamentName,
  });

  @override
  State<MatchesScreen> createState() => _MatchesScreenState();
}

class _MatchesScreenState extends State<MatchesScreen> {
  final supabase = Supabase.instance.client;
  final LocalAuthentication _localAuth = LocalAuthentication();
  late Future<MatchData> _future;

  MatchData? _cache;
  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<bool> _confirmWithBiometrics() async {
    try {
      final isSupported = await _localAuth.isDeviceSupported();
      if (!isSupported) {
        return true;
      }

      final didAuth = await _localAuth.authenticate(
        localizedReason:
            'Confirm with Face ID / Touch ID to submit a prediction',
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
          useErrorDialogs: true,
        ),
      );

      return didAuth;
    } on PlatformException catch (e) {
      if (!mounted) return false;

      if (e.code == auth_error.notAvailable) {
        showSnackBar(context, 'Biometric authentication not available');
        return false;
      }
      if (e.code == auth_error.notEnrolled) {
        showSnackBar(context, 'No Face ID / Touch ID enrolled');
        return false;
      }

      showSnackBar(context, 'Authentication error: ${e.message ?? e.code}');
      return false;
    } catch (e) {
      if (!mounted) return false;
      showSnackBar(context, 'Authentication failed: $e');
      return false;
    }
  }

  bool _isPredictionClosed({
    required bool finished,
    required DateTime? startTime,
  }) {
    if (finished) return true;
    if (startTime == null) return false;

    return !DateTime.now().toUtc().isBefore(startTime.toUtc());
  }

  void _applyPredictionToUi(Prediction p) {
    final current = _cache;
    if (current == null) return;

    final nextMap = Map<int, Prediction>.from(current.myPredictionByMatchId);
    nextMap[p.matchId] = p;

    final next = MatchData(
      matches: current.matches,
      teamNameById: current.teamNameById,
      teamCodeById: current.teamCodeById,
      myPredictionByMatchId: nextMap,
    );

    _cache = next;
    setState(() {
      _future = Future.value(next);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        backgroundColor: Colors.transparent,
        automaticallyImplyLeading: false,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomLeft,
              colors: [AppColors.blueDark, AppColors.blueLight],
            ),
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          widget.tournamentName ?? 'Tournament',
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
      body: FutureBuilder<MatchData>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorState(
              message: 'Failed to load matches.\n${snap.error}',
              onRetry: () => setState(() => _future = _load()),
            );
          }

          final data = snap.data!;
          if (data.matches.isEmpty) {
            return const Center(child: Text('No matches found'));
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: data.matches.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final m = data.matches[i];
              final matchId = (m['id'] as num).toInt();

              final homeId = (m['home_team_id'] as num?)?.toInt();
              final awayId = (m['away_team_id'] as num?)?.toInt();

              final homeName = homeId == null
                  ? 'Home'
                  : (data.teamNameById[homeId] == '' ? 'Home team' : data.teamNameById[homeId]!);
              final awayName = awayId == null
                  ? 'Away'
                  : (data.teamNameById[awayId] == '' ? 'Away team' : data.teamNameById[awayId]!);

              final homeCode = homeId == null
                  ? 'TBD'
                  : (data.teamCodeById[homeId] == '' ? 'TBD' : data.teamCodeById[homeId]!);
              final awayCode = awayId == null
                  ? 'TBD'
                  : (data.teamCodeById[awayId] == '' ? 'TBD' : data.teamCodeById[awayId]!);

              final startTime = DateTime.tryParse(
                m['start_time']?.toString() ?? '',
              );
              final finished = (m['game_finished'] as bool?) ?? false;

              final homeScore = (m['home_team_score'] as num?)?.toInt();
              final awayScore = (m['away_team_score'] as num?)?.toInt();

              final myPred = data.myPredictionByMatchId[matchId];
              final myPredictionText = myPred == null
                  ? 'No prediction made'
                  : 'Your prediction: ${myPred.home} : ${myPred.away}';

              final closed = _isPredictionClosed(
                finished: finished,
                startTime: startTime,
              );

              final VoidCallback? onEdit = closed
                  ? null
                  : () async {
                      final ok = await _confirmWithBiometrics();
                      if (!ok) return;

                      final saved = await _openPredictDialog(
                        matchId: matchId,
                        homeTeam: homeName,
                        awayTeam: awayName,
                        finished: finished,
                        startTime: startTime,
                        existing: myPred,
                      );
                      if (saved != null) _applyPredictionToUi(saved);
                    };

              return MatchCard(
                homeTeam: homeName,
                awayTeam: awayName,
                homeCode: homeCode,
                awayCode: awayCode,
                startTime: startTime,
                finished: finished,
                homeScore: homeScore,
                awayScore: awayScore,
                myPredictionText: myPredictionText,
                onEdit: onEdit,
              );
            },
          );
        },
      ),
    );
  }
}
