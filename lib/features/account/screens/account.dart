import 'package:flutter/material.dart';
import 'package:football_prediction/shared/utils/snackbar.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../auth/screens/login_screen.dart';
import '../../../shared/widgets/states.dart';
import '../../../shared/widgets/logo_title.dart';
import '../../../core/constants/app_colors.dart';
import '../models/account_stats.dart';
import '../models/account_user_info.dart';
import '../../../core/storage/cache_store.dart';

part '../widgets/stat_line.dart';
part '../services/account_services.dart';
part '../dialogs/change_username.dart';

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key});

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final supabase = Supabase.instance.client;
  late final _AccountService _service;

  late Future<AccountStats> _future;
  String _displayName = 'User';
  String _username = '—';

  @override
  void initState() {
    super.initState();
    _service = _AccountService(supabase);
    _future = _loadStats();
    _loadUsernameAndFullName();
  }

  Future<void> _loadUsernameAndFullName() async {
    final user = supabase.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _displayName = 'User';
        _username = '—';
      });
      return;
    }

    final info = await _service.loadUserInfo(user);
    if (!mounted) return;
    setState(() {
      _displayName = info.displayName;
      _username = info.username;
    });
  }

  Future<void> _changeUsername() async {
  final user = supabase.auth.currentUser;
  if (user == null) return;

  final next = await _showChangeUsernameDialog(
    context: context,
    currentUsername: _username,
    onSave: (next) async {
      await _service.updateUsername(userId: user.id, nextUsername: next);
    },
  );

  if (!mounted || next == null) return;

  setState(() => _username = next);
  showSnackBar(context, 'Username updated');
}

  Future<AccountStats> _loadStats() async {
    final user = supabase.auth.currentUser;
    return _service.loadStats(user);
  }

  @override
  Widget build(BuildContext context) {
    final user = supabase.auth.currentUser;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.background,
        elevation: 0,
        automaticallyImplyLeading: false,
        titleSpacing: 32,
        title: const LogoTitle('Welcome back!'),
      ),
      body: FutureBuilder<AccountStats>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ErrorState(
              message: 'Failed to load account.\n${snap.error}',
              onRetry: () => setState(() => _future = _loadStats()),
            );
          }

          final stats =
              snap.data ??
              AccountStats(
                predictionsCount: 0,
                tournamentsCount: 0,
                groupsCount: 0,
                accuracyText: '—',
              );

          return Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Text(
                    _displayName,
                    style: const TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      color: AppColors.blueDark,
                    ),
                  ),
                ),

                const SizedBox(height: 18),

                Row(
                  children: [
                    Text(
                      'Username: $_username',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.grey.shade800,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: GestureDetector(
                        onTap: _changeUsername,
                        child: Container(
                          width: 28,
                          height: 28,
                          decoration: const BoxDecoration(
                            color: AppColors.accentPeach,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.edit,
                            size: 16,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Text(
                  'Email: ${user?.email ?? ''}',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                ),

                const SizedBox(height: 24),

                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black,
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        decoration: const BoxDecoration(
                          color: AppColors.blueDark,
                          borderRadius: BorderRadius.vertical(
                            top: Radius.circular(14),
                          ),
                        ),
                        child: const Text(
                          'My Statistics',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                            fontSize: 15,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      _UserStats(
                        label: 'Predictions made:',
                        value: stats.predictionsCount.toString(),
                      ),
                      const SizedBox(height: 14),

                      _UserStats(label: 'Accuracy:', value: stats.accuracyText),
                      const SizedBox(height: 14),

                      _UserStats(
                        label: 'Tournaments:',
                        value: stats.tournamentsCount.toString(),
                      ),
                      const SizedBox(height: 14),

                      _UserStats(
                        label: 'Groups:',
                        value: stats.groupsCount.toString(),
                      ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),

                const Spacer(),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.logout),
                    label: const Text('Log out'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentOrange,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () async {
                      await supabase.auth.signOut();

                      if (!context.mounted) return;

                      Navigator.of(context).pushAndRemoveUntil(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                        (_) => false,
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
