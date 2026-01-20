import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../tournaments/screens/matches.dart';
import '../services/home_services.dart';
import '../../../shared/widgets/logo_title.dart';
import '../../../core/constants/app_colors.dart';
import '../models/home_data.dart';
import '../widgets/home_match_card.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final supabase = Supabase.instance.client;

  late Future<HomeData> _future;

  @override
  void initState() {
    super.initState();
    _future = HomeService(supabase).loadHome();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 32,
        title: const LogoTitle('Welcome back!'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(32),
        child: FutureBuilder<HomeData>(
          future: _future,
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(
                child: Text(
                  'Failed to load home.\n${snap.error}',
                  textAlign: TextAlign.center,
                ),
              );
            }

            final data =
                snap.data ??
                HomeData(matches: const [], teamCodeById: const {});

            final matches = data.matches;

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (matches.isEmpty)
                  const Expanded(
                    child: Center(child: Text('No upcoming matches')),
                  )
                else
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black,
                          blurRadius: 12,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomLeft,
                              colors: [AppColors.blueDark, AppColors.blueLight],
                            ),
                            borderRadius: BorderRadius.only(
                              topLeft: Radius.circular(16),
                              topRight: Radius.circular(16),
                            ),
                          ),
                          child: const Text(
                            'Upcoming',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w900,
                              fontSize: 18,
                            ),
                          ),
                        ),

                        ListView.separated(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 14,
                          ),
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: matches.length,
                          separatorBuilder: (_, __) => Divider(
                            height: 26,
                            thickness: 1,
                            color: const Color(0xFFE6EAF2),
                          ),
                          itemBuilder: (context, i) {
                            final m = matches[i];

                            final start = DateTime.tryParse(
                              m['start_time']?.toString() ?? '',
                            );
                            if (start == null) return const SizedBox.shrink();

                            final homeId = (m['home_team_id'] as num?)?.toInt();
                            final awayId = (m['away_team_id'] as num?)?.toInt();
                            if (homeId == null || awayId == null) {
                              return const SizedBox.shrink();
                            }

                            final tournamentId = (m['tournament_id'] as num)
                                .toInt();
                            final tournamentName =
                                (m['tournament']?['name'] ?? '')
                                    .toString()
                                    .trim();

                            final homeCode = data.teamCodeById[homeId] != '' ? data.teamCodeById[homeId]! : 'TBD';
                            final awayCode = data.teamCodeById[awayId] != '' ? data.teamCodeById[awayId]! : 'TBD';

                            return HomeMatchCard(
                              startTime: start,
                              tournamentName: tournamentName.isEmpty
                                  ? 'Tournament'
                                  : tournamentName,
                              homeCode: homeCode,
                              awayCode: awayCode,
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => MatchesScreen(
                                      tournamentId: tournamentId,
                                      tournamentName: tournamentName.isEmpty
                                          ? null
                                          : tournamentName,
                                    ),
                                  ),
                                );
                              },
                            );
                          },
                        ),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
