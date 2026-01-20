import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'matches.dart';

import '../../../core/constants/app_colors.dart';
import '../../../shared/widgets/logo_title.dart';
import '../../../shared/widgets/states.dart';
import '../../../shared/widgets/tab_pills.dart';
import '../widgets/tournament_card.dart';
import '../services/tournament_services.dart';

class TournamentsScreen extends StatefulWidget {
  const TournamentsScreen({super.key});

  @override
  State<TournamentsScreen> createState() => _TournamentsScreenState();
}

class _TournamentsScreenState extends State<TournamentsScreen> {
  final supabase = Supabase.instance.client;

  late final TournamentsService _service = TournamentsService(supabase);

  String _tab = 'ongoing';
  late Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = _service.fetchTournaments(tab: _tab);
  }

  void _setTab(String tab) {
    if (_tab == tab) return;
    setState(() {
      _tab = tab;
      _future = _service.fetchTournaments(tab: _tab); 
    });
  }

  String _formatDate(dynamic value) {
    if (value == null) return '';
    final s = value.toString();
    if (s.length >= 10) {
      final y = s.substring(0, 4);
      final m = s.substring(5, 7);
      final d = s.substring(8, 10);
      return '$d.$m.$y';
    }
    return s;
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
        title: const LogoTitle('Tournaments'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            TabPills(
              value: _tab,
              onChanged: _setTab,
              labels: const [
                ('ongoing', 'Ongoing'),
                ('upcoming', 'Upcoming'),
                ('past', 'Past'),
              ],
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
                      message: 'Failed to load tournaments.\n${snap.error}',
                      onRetry: () => setState(
                        () => _future = _service.fetchTournaments(tab: _tab), // ✅ changed
                      ),
                    );
                  }

                  final items = snap.data ?? [];
                  if (items.isEmpty) {
                    return const EmptyState(
                      title: 'No tournaments',
                      subtitle: 'Nothing here yet for this category.',
                    );
                  }

                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, i) {
                      final t = items[i];

                      final id = (t['id'] as num).toInt();
                      final name = (t['name'] ?? '').toString();
                      final year = t['year'] == null ? null : (t['year'] as num).toInt();

                      final start = _formatDate(t['start_date']);
                      final end = _formatDate(t['end_date']);
                      final subtitle = [
                        if (year != null) year.toString(),
                        if (start.isNotEmpty && end.isNotEmpty) '$start – $end',
                      ].join(' • ');

                      return TournamentCard(
                        title: name,
                        subtitle: subtitle,
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => MatchesScreen(
                                tournamentId: id,
                                tournamentName: t['name'] as String?,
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