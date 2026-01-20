import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

class TabPills extends StatelessWidget {
  final String value;
  final void Function(String) onChanged;
  final List<(String, String)> labels;

  const TabPills({
    super.key,
    required this.value,
    required this.onChanged,
    required this.labels,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: labels.map((e) {
        final key = e.$1;
        final text = e.$2;
        final selected = key == value;

        return Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                elevation: 0,
                minimumSize: const Size.fromHeight(46),
                padding: const EdgeInsets.symmetric(vertical: 12),
                backgroundColor: selected ? AppColors.blue : Colors.white,
                foregroundColor: selected ? Colors.white : AppColors.blue,
                side: BorderSide(color: AppColors.blue),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: () => onChanged(key),
              child: Text(text, style: const TextStyle(fontSize: 14)),
            ),
          ),
        );
      }).toList(),
    );
  }
}
