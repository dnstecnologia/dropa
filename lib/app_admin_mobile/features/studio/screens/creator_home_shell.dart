import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_events_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_hints_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/screens/creator_profile_screen.dart';
import 'package:oenigma/app_admin_mobile/features/studio/widgets/studio_enigma_ui.dart';
import 'package:oenigma/core/utils/app_colors.dart';

/// Navegação principal mobile-first do Studio Creator (padrão visual Enigma).
class CreatorHomeShell extends StatefulWidget {
  const CreatorHomeShell({super.key});

  @override
  State<CreatorHomeShell> createState() => _CreatorHomeShellState();
}

class _CreatorHomeShellState extends State<CreatorHomeShell> {
  int _selectedIndex = 0;

  static const _screens = [
    CreatorEventsScreen(),
    CreatorHintsScreen(),
    CreatorProfileScreen(),
  ];

  void _onTap(int index) {
    if (_selectedIndex != index) {
      HapticFeedback.lightImpact();
      setState(() => _selectedIndex = index);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: EnigmaStudioTokens.bg,
      body: IndexedStack(
        index: _selectedIndex,
        children: _screens,
      ),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: EnigmaStudioTokens.bg.withValues(alpha: 0.96),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.5),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
          border: const Border(
            top: BorderSide(color: EnigmaStudioTokens.border, width: 1.0),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 4),
            child: BottomNavigationBar(
              backgroundColor: Colors.transparent,
              type: BottomNavigationBarType.fixed,
              selectedItemColor: AppColors.amareloVale,
              unselectedItemColor: AppColors.cinzaMedio,
              elevation: 0,
              currentIndex: _selectedIndex,
              onTap: _onTap,
              selectedLabelStyle: GoogleFonts.cinzel(
                fontWeight: FontWeight.w900,
                fontSize: 10,
                letterSpacing: 0.8,
              ),
              unselectedLabelStyle: GoogleFonts.cinzel(
                fontWeight: FontWeight.w700,
                fontSize: 9.5,
                letterSpacing: 0.6,
              ),
              items: [
                _buildNavItem(
                  icon: FontAwesomeIcons.compassDrafting,
                  label: 'ESTÚDIO',
                ),
                _buildNavItem(
                  icon: FontAwesomeIcons.lightbulb,
                  label: 'PISTAS',
                ),
                _buildNavItem(
                  icon: FontAwesomeIcons.userAstronaut,
                  label: 'CRIADOR',
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  BottomNavigationBarItem _buildNavItem({
    required FaIconData icon,
    required String label,
  }) {
    return BottomNavigationBarItem(
      icon: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: FaIcon(icon, size: 18),
      ),
      activeIcon: Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: EnigmaStudioTokens.surface,
            border: Border.all(
              color: AppColors.verdeVale.withValues(alpha: 0.6),
              width: 1.2,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: AppColors.verdeVale.withValues(alpha: 0.2),
                blurRadius: 8,
              ),
            ],
          ),
          child: FaIcon(
            icon,
            size: 18,
            color: AppColors.verdeVale,
          ),
        ),
      ),
      label: label,
    );
  }
}
