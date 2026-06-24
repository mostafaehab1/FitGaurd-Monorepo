import 'package:fit_guard_app/Core/constants/app_colors.dart';
import 'package:fit_guard_app/presentation/screens/home/home_screen.dart';
import 'package:fit_guard_app/presentation/screens/nutriton/nutrition_screen.dart';
import 'package:fit_guard_app/presentation/screens/profile/profile_screen.dart';
import 'package:fit_guard_app/presentation/screens/settings/settings_screen.dart';
import 'package:fit_guard_app/presentation/screens/workouts/workout_plan_screen.dart';
import 'package:flutter/material.dart';

class CurvedBottomNav extends StatefulWidget {
  final int initialIndex;

  const CurvedBottomNav({super.key, this.initialIndex = 0});

  @override
  State<CurvedBottomNav> createState() => _CurvedBottomNavState();
}

class _CurvedBottomNavState extends State<CurvedBottomNav> {
  late int index = widget.initialIndex.clamp(0, 4);
  late final List<Widget> screens = [
    HomeScreenDark(onTabChange: _selectTab),
    const WorkoutPlanScreen(),
    const NutritionScreen(),
    const SettingsScreen(),
    ProfileScreen(onTabChange: _selectTab),
  ];

  void _selectTab(int value) {
    if (value == index || value < 0 || value >= screens.length) return;
    setState(() => index = value);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: IndexedStack(index: index, children: screens),
    bottomNavigationBar: DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: _selectTab,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.fitness_center_outlined),
            selectedIcon: Icon(Icons.fitness_center_rounded),
            label: 'Workouts',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_outlined),
            selectedIcon: Icon(Icons.restaurant_rounded),
            label: 'Nutrition',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Settings',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person_rounded),
            label: 'Profile',
          ),
        ],
      ),
    ),
  );
}
