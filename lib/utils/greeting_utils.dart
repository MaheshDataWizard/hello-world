import 'package:flutter/material.dart';

enum TimeOfDayCategory { morning, afternoon, evening, night }

class GreetingInfo {
  final String title;
  final String subtitle;
  final String periodLabel;
  final IconData icon;
  final Color primaryColor;
  final Color softTint;
  final Color gradientStart;
  final Color gradientEnd;
  final TimeOfDayCategory category;

  const GreetingInfo({
    required this.title,
    required this.subtitle,
    required this.periodLabel,
    required this.icon,
    required this.primaryColor,
    required this.softTint,
    required this.gradientStart,
    required this.gradientEnd,
    required this.category,
  });
}

class GreetingUtils {
  /// Determines greeting information based on the provided [dateTime].
  /// Uses a calm, cohesive cold-toned palette across all times of day.
  static GreetingInfo getGreetingInfo(DateTime dateTime, String userName) {
    final hour = dateTime.hour;

    if (hour >= 5 && hour < 12) {
      return GreetingInfo(
        title: 'Good Morning, $userName!',
        subtitle: 'Hope you have a calm and productive day ahead.',
        periodLabel: 'Morning',
        icon: Icons.wb_sunny_rounded,
        primaryColor: const Color(0xFF2B7A9B),
        softTint: const Color(0xFFE1F0F6),
        gradientStart: const Color(0xFFFFFFFF),
        gradientEnd: const Color(0xFFE8F3F8),
        category: TimeOfDayCategory.morning,
      );
    } else if (hour >= 12 && hour < 17) {
      return GreetingInfo(
        title: 'Good Afternoon, $userName!',
        subtitle: 'Hope your day is flowing smoothly.',
        periodLabel: 'Afternoon',
        icon: Icons.wb_sunny_outlined,
        primaryColor: const Color(0xFF2F6690),
        softTint: const Color(0xFFE3EEF7),
        gradientStart: const Color(0xFFFFFFFF),
        gradientEnd: const Color(0xFFE9F1F8),
        category: TimeOfDayCategory.afternoon,
      );
    } else if (hour >= 17 && hour < 22) {
      return GreetingInfo(
        title: 'Good Evening, $userName!',
        subtitle: 'Time to unwind and enjoy a peaceful evening.',
        periodLabel: 'Evening',
        icon: Icons.nights_stay_outlined,
        primaryColor: const Color(0xFF475B8D),
        softTint: const Color(0xFFE6EAF5),
        gradientStart: const Color(0xFFFFFFFF),
        gradientEnd: const Color(0xFFECEFF8),
        category: TimeOfDayCategory.evening,
      );
    } else {
      return GreetingInfo(
        title: 'Good Night, $userName!',
        subtitle: 'Rest well and recharge for tomorrow.',
        periodLabel: 'Night',
        icon: Icons.bedtime_rounded,
        primaryColor: const Color(0xFF2B4C6F),
        softTint: const Color(0xFFE2EAF2),
        gradientStart: const Color(0xFFFFFFFF),
        gradientEnd: const Color(0xFFE5EDF5),
        category: TimeOfDayCategory.night,
      );
    }
  }
}
