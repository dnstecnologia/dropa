import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:oenigma/core/services/sound_service.dart';
import 'package:oenigma/core/utils/app_colors.dart';

/// Guia rápido de 1ª vez explicando o funcionamento dos 3 sinais no raio de 300m
/// (Visão AR, Radar Sonar e Mapa Tático). Pode ser dispensado permanentemente.
class TacticalToolsOnboardingBanner extends StatefulWidget {
  const TacticalToolsOnboardingBanner({super.key});

  @override
  State<TacticalToolsOnboardingBanner> createState() =>
      _TacticalToolsOnboardingBannerState();
}

class _TacticalToolsOnboardingBannerState
    extends State<TacticalToolsOnboardingBanner> {
  static const String _prefKey = 'seen_tactical_tools_onboarding_v1';
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _checkVisibility();
  }

  Future<void> _checkVisibility() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getBool(_prefKey) ?? false;
      if (!seen && mounted) {
        setState(() => _visible = true);
      }
    } catch (_) {}
  }

  Future<void> _dismiss() async {
    HapticFeedback.lightImpact();
    SoundService.playClick();
    setState(() => _visible = false);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_prefKey, true);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!_visible) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.amareloVale.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.amareloVale.withValues(alpha: 0.4),
          width: 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const FaIcon(
                FontAwesomeIcons.compassDrafting,
                color: AppColors.amareloVale,
                size: 13,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'COMO FUNCIONAM OS SENSORES',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.cinzel(
                    color: AppColors.amareloVale,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: _dismiss,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.amareloVale.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'ENTENDI',
                    style: GoogleFonts.cinzel(
                      color: AppColors.amareloVale,
                      fontSize: 8.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Quando ativados com despiste, Radar, Mapa e Visão AR mostram 3 pontos num raio de 300m — apenas 1 é a relíquia real e os outros 2 são sinais falsos. Combine o termômetro de distância com a câmera AR para acertar!',
            style: GoogleFonts.inter(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 11,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }
}
