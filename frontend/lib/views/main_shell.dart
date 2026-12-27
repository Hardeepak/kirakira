import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/app_colors.dart';
import '../core/app_state.dart';
import 'home_screen.dart';
import 'tracker_screen.dart';
import 'ai_engine_screen.dart';
import 'loan_manager_screen.dart';
import 'profile_screen.dart';

class MainShell extends StatefulWidget {
  final int initialIndex;

  const MainShell({super.key, this.initialIndex = 0});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late int _selectedIndex;
  int _lastCoachStep = -1;

  @override
  void initState() {
    super.initState();
    _selectedIndex = widget.initialIndex;
  }

  void _selectTab(int index) {
    if (_selectedIndex == index) return;
    setState(() => _selectedIndex = index);
  }

  Widget _buildActivePage() {
    switch (_selectedIndex) {
      case 0:
        return HomeScreen(onOpenAiPlan: () => _selectTab(2));
      case 1:
        return TrackerScreen(onOpenAiPlan: () => _selectTab(2));
      case 2:
        return AiEngineScreen(onOpenTracker: () => _selectTab(1));
      case 3:
        return LoanManagerScreen(onOpenAiPlan: () => _selectTab(2));
      case 4:
        return const ProfileScreen();
      default:
        return HomeScreen(onOpenAiPlan: () => _selectTab(2));
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppStateNotifier>();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Auto-navigate tabs as user steps through Onboarding / App Guide:
    // 0 = Tracker (tab 1) -> 1 = Loans (tab 3) -> 2 = AI Engine (tab 2) -> 3 = Home (tab 0)
    int tabForCoachStep(int step) {
      switch (step) {
        case 0:
          return 1; // Tracker
        case 1:
          return 3; // Loans
        case 2:
          return 2; // AI Engine
        default:
          return 0; // Home
      }
    }

    if (appState.showCoachMarks && appState.coachStep != _lastCoachStep) {
      _lastCoachStep = appState.coachStep;
      final targetTab = tabForCoachStep(appState.coachStep);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _selectedIndex != targetTab) {
          setState(() => _selectedIndex = targetTab);
        }
      });
    } else if (!appState.showCoachMarks) {
      _lastCoachStep = -1;
    }

    return Scaffold(
      backgroundColor: AppColors.bg(context),
      body: _buildActivePage(),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppColors.card(context),
          border: Border(
            top: BorderSide(color: AppColors.border(context), width: 1),
          ),
          boxShadow: isDark
              ? []
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 16,
                    offset: const Offset(0, -4),
                  ),
                ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 68,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Row(
                  children: [
                    _NavTabItem(
                      icon: Icons.home_outlined,
                      label: 'Home',
                      isSelected: _selectedIndex == 0,
                      onTap: () => _selectTab(0),
                    ),
                    _NavTabItem(
                      icon: Icons.receipt_long_outlined,
                      label: 'Tracker',
                      isSelected: _selectedIndex == 1,
                      onTap: () => _selectTab(1),
                    ),
                    // Center spacer for elevated AI Engine button
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => _selectTab(2),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            const SizedBox(height: 36),
                            Text(
                              'AI Engine',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: _selectedIndex == 2
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                                color: _selectedIndex == 2
                                    ? AppColors.primary
                                    : AppColors.textSecondary(context),
                              ),
                            ),
                            const SizedBox(height: 6),
                          ],
                        ),
                      ),
                    ),
                    _NavTabItem(
                      icon: Icons.credit_card_outlined,
                      label: 'Loans',
                      isSelected: _selectedIndex == 3,
                      onTap: () => _selectTab(3),
                    ),
                    _NavTabItem(
                      icon: Icons.person_outline,
                      label: 'Profile',
                      isSelected: _selectedIndex == 4,
                      onTap: () => _selectTab(4),
                    ),
                  ],
                ),

                // Elevated Glowing Teal Center AI Engine Button
                Positioned(
                  top: -16,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: GestureDetector(
                      onTap: () => _selectTab(2),
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: AppColors.heroGradient,
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primary.withValues(
                                    alpha: _selectedIndex == 2 ? 0.50 : 0.32,
                                  ),
                                  blurRadius: _selectedIndex == 2 ? 18 : 12,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                              border: Border.all(
                                color: AppColors.card(context),
                                width: 3,
                              ),
                            ),
                            child: const Icon(
                              Icons.bolt_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          if (appState.aiNeedsReview)
                            Positioned(
                              top: 2,
                              right: 2,
                              child: Container(
                                width: 13,
                                height: 13,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF59E0B),
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.card(context),
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavTabItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isSelected
        ? AppColors.primary
        : AppColors.textSecondary(context);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: color, size: 23),
            const SizedBox(height: 4),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w500,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
