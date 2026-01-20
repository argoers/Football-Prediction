import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';

class LogoTitle extends StatelessWidget {
  final String title;

  const LogoTitle(this.title, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: AppColors.blueDark,
          ),
        ),
        const Spacer(),
        Image.asset(
          'assets/images/logo.png',
          width: 40,
          height: 40,
          fit: BoxFit.contain,
        ),
      ],
    );
  }
}
