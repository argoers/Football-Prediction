import 'package:flutter/material.dart';
import '../../../shared/widgets/flag_circle.dart';

class HomeMatchCard extends StatelessWidget {
  final DateTime startTime;
  final String tournamentName;

  final String homeCode;
  final String awayCode;

  final VoidCallback onTap;

  const HomeMatchCard({
    super.key,
    required this.startTime,
    required this.tournamentName,
    required this.homeCode,
    required this.awayCode,
    required this.onTap,
  });

  String _fmtDate(DateTime? t) {
    if (t == null) return '';
    return '${t.day.toString().padLeft(2, '0')}.'
        '${t.month.toString().padLeft(2, '0')} '
        '${t.hour.toString().padLeft(2, '0')}:'
        '${t.minute.toString().padLeft(2, '0')}';
  }

  String _flagAsset(String code) {
    final c = code.trim().toUpperCase();
    if (c.isEmpty) return '';
    return '$c.png';
  }

  @override
  Widget build(BuildContext context) {
    final timeText = _fmtDate(startTime);

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Expanded(
              child: Row(
                children: [
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FlagCircle(assetPath: _flagAsset(homeCode)),
                      const SizedBox(height: 8),
                      Text(
                        homeCode.toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(width: 10),

                  const Text(
                    'VS',
                    style: TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      color: Colors.black87,
                    ),
                  ),

                  const SizedBox(width: 10),

                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FlagCircle(assetPath: _flagAsset(awayCode)),
                      const SizedBox(height: 8),
                      Text(
                        awayCode.toUpperCase(),
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            SizedBox(
              width: 110,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    tournamentName,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w900,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    timeText,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Colors.grey.shade700,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
